
import os

file_path = r'c:\Users\hussi\Desktop\nish_services\nishservices\lib\course_reviews_page.dart'

with open(file_path, 'r', encoding='utf-8') as f:
    lines = f.readlines()

# Truncate after line 663 (indices 0-662 are kept)
# Original file ends around line 842.
# We want to keep lines 0-662 (line 663 is the closing brace '}')
# And remove everything after line 663.

new_content = lines[:663]

with open(file_path, 'w', encoding='utf-8') as f:
    f.writelines(new_content)

print(f"Truncated file to {len(new_content)} lines.")
