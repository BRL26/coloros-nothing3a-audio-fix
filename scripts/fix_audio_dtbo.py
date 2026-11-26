#!/usr/bin/env python3
"""
Patch dtbo.img to fix audio on Nothing Phone 3a (Cliffs ATP variant)
Changes:
  qcom,wsa-max-devs = <0x00>  ->  qcom,wsa-max-devs = <0x02>
  qcom,wcn-bt = <0x00>        ->  qcom,wcn-bt = <0x01>
"""

import struct
import sys
import os

def patch_dtb(dtb_data):
    """Patch a single DTB blob"""
    # Search for the property patterns in the DTB
    # qcom,wsa-max-devs = <0x00>  ->  qcom,wsa-max-devs = <0x02>
    # qcom,wcn-bt = <0x00>        ->  qcom,wcn-bt = <0x01>
    
    # In DTB format, properties are encoded as:
    # [tag: 0x00000003 (FDT_PROP)] [len: 4 bytes] [name_offset: 4 bytes] [value...]
    
    # We'll do a simpler binary search and replace for the specific values
    # The property values are 32-bit integers in big-endian
    
    # Pattern: "qcom,wsa-max-devs" followed by value 0x00000000
    # Pattern: "qcom,wcn-bt" followed by value 0x00000000
    
    # Find strings table offset
    if len(dtb_data) < 40:
        return dtb_data, False
    
    magic, totalsize, off_dt_struct, off_dt_strings, off_mem_rsvmap, version, last_comp_version, boot_cpuid_phys, size_dt_strings, size_dt_struct = struct.unpack('>10I', dtb_data[0:40])
    
    if magic != 0xd00dfeed:
        return dtb_data, False
    
    # Get strings table
    strings_table = dtb_data[off_dt_strings:off_dt_strings + size_dt_strings]
    struct_block = dtb_data[off_dt_struct:off_dt_struct + size_dt_struct]
    
    # Find property name offsets
    wsa_name = b"qcom,wsa-max-devs\x00"
    bt_name = b"qcom,wcn-bt\x00"
    
    wsa_name_off = strings_table.find(wsa_name)
    bt_name_off = strings_table.find(bt_name)
    
    if wsa_name_off == -1 or bt_name_off == -1:
        print("  Property names not found in strings table")
        return dtb_data, False
    
    print(f"  Found qcom,wsa-max-devs at string offset {wsa_name_off}")
    print(f"  Found qcom,wcn-bt at string offset {bt_name_off}")
    
    # Now search in struct block for these property tags
    # FDT_PROP = 0x00000003
    # Format: tag(4) + len(4) + nameoff(4) + value(len) + padding
    
    modified = False
    struct_list = bytearray(struct_block)
    
    i = 0
    while i < len(struct_list) - 12:
        tag = struct.unpack('>I', struct_list[i:i+4])[0]
        if tag == 0x00000003:  # FDT_PROP
            prop_len = struct.unpack('>I', struct_list[i+4:i+8])[0]
            name_off = struct.unpack('>I', struct_list[i+8:i+12])[0]
            
            if name_off == wsa_name_off and prop_len == 4:
                # Found qcom,wsa-max-devs property
                val_offset = i + 12
                old_val = struct.unpack('>I', struct_list[val_offset:val_offset+4])[0]
                print(f"  Found qcom,wsa-max-devs = <0x{old_val:08x}> at struct offset {i}")
                if old_val == 0:
                    struct_list[val_offset:val_offset+4] = struct.pack('>I', 2)
                    print(f"  Patched to <0x00000002>")
                    modified = True
            
            elif name_off == bt_name_off and prop_len == 4:
                # Found qcom,wcn-bt property
                val_offset = i + 12
                old_val = struct.unpack('>I', struct_list[val_offset:val_offset+4])[0]
                print(f"  Found qcom,wcn-bt = <0x{old_val:08x}> at struct offset {i}")
                if old_val == 0:
                    struct_list[val_offset:val_offset+4] = struct.pack('>I', 1)
                    print(f"  Patched to <0x00000001>")
                    modified = True
        
        # Move to next tag (4-byte aligned)
        i += 4
    
    if modified:
        # Rebuild DTB
        new_dtb = bytearray(dtb_data)
        new_dtb[off_dt_struct:off_dt_struct + size_dt_struct] = struct_list
        # Update totalsize if struct size changed (it shouldn't since we're replacing 4 bytes with 4 bytes)
        return bytes(new_dtb), True
    
    return dtb_data, False

def main():
    dtbo_path = "/home/brl/Projects/ColorOS17-Nothing3a-v3/images/dtbo.img"
    backup_path = "/home/brl/Projects/ColorOS17-Nothing3a-v3/images/dtbo.img.backup"
    output_path = "/home/brl/Projects/ColorOS17-Nothing3a-v3/images/dtbo.img.patched"
    
    with open(dtbo_path, 'rb') as f:
        data = f.read()
    
    # Backup original
    with open(backup_path, 'wb') as f:
        f.write(data)
    print(f"Backed up original to {backup_path}")
    
    # Parse DTBO header (big-endian)
    magic, version, total_size, header_size, dt_entry_size, dt_entry_count, dt_entries_offset, page_size = struct.unpack('>8I', data[0:32])
    
    print(f"DTBO Header:")
    print(f"  Magic: 0x{magic:08x}")
    print(f"  Version: {version}")
    print(f"  Total size: {total_size}")
    print(f"  Entry size: {dt_entry_size}")
    print(f"  Entry count: {dt_entry_count}")
    print(f"  Entries offset: {dt_entries_offset}")
    
    if magic != 0xd7b7ab1e:
        print("ERROR: Not a valid Android DTBO image")
        return 1
    
    # Parse entries and patch ATP variants
    new_data = bytearray(data)
    patched_count = 0
    
    for i in range(dt_entry_count):
        entry_offset = dt_entries_offset + i * dt_entry_size
        if entry_offset + 32 > len(data):
            break
        
        platform_id, variant_id, subtype, size, offset, *reserved = struct.unpack('>8I', data[entry_offset:entry_offset+32])
        
        if offset + size > len(data):
            continue
        
        dtb_data = data[offset:offset+size]
        
        # Check if this is an ATP variant by looking at model string
        if b"Cliffs ATP" in dtb_data or b"cliffs-atp" in dtb_data:
            print(f"\nEntry {i}: Cliffs ATP variant (offset 0x{offset:x}, size {size})")
            print(f"  Platform ID: 0x{platform_id:08x}, Variant ID: 0x{variant_id:08x}")
            
            patched_dtb, modified = patch_dtb(dtb_data)
            if modified:
                new_data[offset:offset+size] = patched_dtb
                patched_count += 1
                print(f"  -> PATCHED")
            else:
                print(f"  -> No changes needed")
    
    if patched_count > 0:
        with open(output_path, 'wb') as f:
            f.write(new_data)
        print(f"\nPatched {patched_count} ATP variant(s)")
        print(f"Output written to {output_path}")
        print(f"Flash with: fastboot flash dtbo {output_path}")
    else:
        print("\nNo ATP variants found or already patched")
    
    return 0

if __name__ == "__main__":
    sys.exit(main())
