/// Encodes a numeric resource type or name for the Win32 resource APIs.
pub(crate) fn int_resource(id: u16) -> *const u16 {
    id as usize as *const u16
}
