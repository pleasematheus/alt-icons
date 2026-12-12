#[path = "../../alt-icons/src/ico.rs"]
mod ico;
#[path = "../../alt-icons/src/ico_layout.rs"]
mod ico_layout;
#[path = "../../alt-icons/src/resource_name.rs"]
mod resource_name;
#[path = "../../alt-icons/src/ico/stale_ids_test.rs"]
mod stale_ids_test;

// Only this variant of the crate's error type is used by the portable ICO code.
#[derive(Debug)]
enum Error {
    MalformedIcon(&'static str),
}

fn main() {
    check_arithmetic();
    check_icon(
        "default.ico",
        include_bytes!("../../fixtures/demo/assets/default.ico"),
    );
    check_icon(
        "dark.ico",
        include_bytes!("../../fixtures/demo/assets/dark.ico"),
    );
    check_invalid_icons();
    stale_ids_test::cleanup_preserves_ids_at_maximum_image_count();
    println!("A limpeza preserva os 65.535 IDs e remove só o último ao manter 65.534 imagens.");
}

fn check_arithmetic() {
    let mut file_offset: usize = 6;
    let mut group_offset: usize = 6;
    for index in 0..=u16::MAX {
        assert_eq!(
            ico_layout::file_entry_offset(index),
            file_offset,
            "ICO {index}"
        );
        assert_eq!(
            ico_layout::group_entry_offset(index),
            group_offset,
            "PE {index}"
        );
        assert_eq!(ico_layout::resource_id(0, index), index);
        assert_eq!(resource_name::int_resource(index) as usize, index as usize);
        if index != u16::MAX {
            assert_eq!(ico_layout::resource_id(1, index) as u32, index as u32 + 1);
        }
        let bytes = index.to_le_bytes();
        assert_eq!(ico_layout::decode_le_u16(bytes[0], bytes[1]), index);
        let high = !index;
        let expected = u32::from_le_bytes([bytes[0], bytes[1], high as u8, (high >> 8) as u8]);
        assert_eq!(ico_layout::decode_le_u32(index, high), expected);
        file_offset += 16;
        group_offset += 14;
    }
    println!(
        "65.536 índices conferidos para offsets ICO, offsets PE, IDs e endereços de recursos."
    );
    assert_eq!(ico_layout::decode_le_u32(u16::MAX, u16::MAX), u32::MAX);
    println!("65.536 combinações conferidas para cada leitor little-endian.");

    assert_eq!(ico_layout::image_end(0, 0), 0);
    assert_eq!(ico_layout::image_end(22, 4), 26);
    assert_eq!(ico_layout::image_end(u32::MAX, 1), 4_294_967_296);
    assert_eq!(ico_layout::image_end(u32::MAX, u32::MAX), 8_589_934_590);
    assert!(!ico_layout::resource_size_is_valid(0));
    assert!(ico_layout::resource_size_is_valid(1));
    assert!(ico_layout::resource_size_is_valid(isize::MAX as usize));
    assert!(!ico_layout::resource_size_is_valid(isize::MAX as usize + 1));
    assert!(!ico_layout::resource_size_is_valid(usize::MAX));
    println!("Limites da faixa de imagem e dos tamanhos de recurso conferidos.");
}

fn check_icon(name: &str, bytes: &[u8]) {
    let images = ico::parse(bytes).expect("fixture ICO válido");
    let mut directory = ico::group_directory(&images, 1);
    let ids = ico::referenced_ids(&directory);
    assert_eq!(ids.len(), images.len());
    assert_eq!(directory.len(), 6 + 14 * ids.len());
    for (index, id) in ids.iter().enumerate() {
        assert_eq!(*id as usize, index + 1);
    }
    directory.pop();
    assert_eq!(ico::referenced_ids(&directory), ids[..ids.len() - 1]);
    println!(
        "{name}: {} imagens e diretório PE conferidos.",
        images.len()
    );
}

fn check_invalid_icons() {
    let original = [
        0, 0, 1, 0, 1, 0, 16, 16, 0, 0, 1, 0, 32, 0, 4, 0, 0, 0, 22, 0, 0, 0, 1, 2, 3, 4,
    ];
    assert_rejected(&original[..5], "shorter than an icon header");
    assert_rejected(&original[..21], "directory is truncated");
    assert_rejected(&original[..25], "an image runs past the end of the file");
    let mut changed = original;
    changed[0] = 1;
    assert_rejected(&changed, "reserved field is not zero");
    changed = original;
    changed[2] = 2;
    assert_rejected(&changed, "not an icon (type is not 1)");
    changed = original;
    changed[4] = 0;
    assert_rejected(&changed, "contains no images");
    changed = original;
    changed[14] = 0;
    assert_rejected(&changed, "an image is empty");
    println!("Sete casos de rejeição do parser conferidos.");
}

fn assert_rejected(bytes: &[u8], expected: &str) {
    match ico::parse(bytes) {
        Err(Error::MalformedIcon(message)) => assert_eq!(message, expected),
        Ok(_) => panic!("o parser aceitou o caso esperado: {expected}"),
    }
}
