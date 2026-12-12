use crate::ico::{group_directory, referenced_ids, stale_ids, Image, FIRST_ICON_ID};

#[cfg_attr(test, test)]
pub(crate) fn cleanup_preserves_ids_at_maximum_image_count() {
    let count = u16::MAX as usize;
    let mut images = Vec::with_capacity(count);
    for _ in 0..count {
        images.push(Image {
            width: 16,
            height: 16,
            colors: 0,
            reserved: 0,
            planes: 1,
            bpp: 32,
            data: &[1],
        });
    }

    let group = group_directory(&images, FIRST_ICON_ID);
    assert_eq!(referenced_ids(&group).len(), count);
    assert!(stale_ids(&group, count).is_empty());
    assert_eq!(stale_ids(&group, count - 1), vec![u16::MAX]);
}
