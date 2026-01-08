
import os

file_path = r'c:\Users\hussi\Desktop\nish_services\nishservices\lib\course_reviews_page.dart'

with open(file_path, 'r', encoding='utf-8') as f:
    lines = f.readlines()

# Truncate after line 660 (which is index 660 since 1-based line 660 is index 659, but line 661 is index 660)
# But wait, looking at the previous file view:
# 660:       ]),
# So we want to keep 660 and everything before it.
# Then we want the closing braces from the end of the file.
# The original file ending was approximately:
#     );
#   }
# }
# The unwanted block starts at 661: `            child: StreamBuilder<QuerySnapshot>(`
# And goes until...
# The duplicate block seems to mimic the old code, ending around 845.
# And then 846-848 seem to be the valid closing braces that were pushed down?
# Let's check 846-848 in previous view... it showed:
# 846:     );
# 847:   }
# 848: }

# So logic:
# Keep lines 0 to 659 (which is 660 lines, ending with line 660).
# Skip lines 660 to 844 (lines 661 to 845).
# Keep lines 845 onwards (line 846 onwards).
# Python slice is [start:end] (exclusive).
# lines[:660] gets 0..659 (lines 1..660).
# lines[845:] gets 845..end (lines 846..end).

new_content = lines[:660] + lines[845:]

with open(file_path, 'w', encoding='utf-8') as f:
    f.writelines(new_content)

print(f"Fixed file. Original lines: {len(lines)}, New lines: {len(new_content)}")
