pub(crate) const FILE_HEADER_LEN: usize = 6;
const FILE_ENTRY_LEN: usize = 16;
pub(crate) const GROUP_ENTRY_LEN: usize = 14;

/// Starts an ICO directory entry. At the image count, this gives the end of the directory.
/// The largest offset is 1,048,566 bytes and fits in `usize` on Windows.
pub(crate) fn file_entry_offset(index: u16) -> usize {
    FILE_HEADER_LEN + index as usize * FILE_ENTRY_LEN
}

pub(crate) fn group_entry_offset(index: u16) -> usize {
    FILE_HEADER_LEN + index as usize * GROUP_ENTRY_LEN
}

/// The `.ico` fields are `u32`; their sum can need 33 bits.
pub(crate) fn image_end(offset: u32, size: u32) -> u64 {
    offset as u64 + size as u64
}

pub(crate) fn resource_id(first_id: u16, index: u16) -> u16 {
    first_id + index
}

/// `from_raw_parts` requires a byte count no larger than `isize::MAX`.
pub(crate) fn resource_size_is_valid(size: usize) -> bool {
    size != 0 && size <= isize::MAX as usize
}

pub(crate) fn decode_le_u16(low_byte: u8, high_byte: u8) -> u16 {
    low_byte as u16 + high_byte as u16 * 256
}

pub(crate) fn decode_le_u32(low_word: u16, high_word: u16) -> u32 {
    low_word as u32 + high_word as u32 * 65_536
}
