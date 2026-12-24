import os
import subprocess
import sys
import stat

# How this works:
# All of the files get copied into ./tests/.
# After this we compile the test.yap (as below)

comp_result = subprocess.run(['./yascl', './tests/.test_temp.yap', './tests/.test_temp'],
                             capture_output=True, text=True)

if comp_result.returncode != 0:
    print("Compilation failed!", file=sys.stderr)
    print(comp_result.stderr, file=sys.stderr)
    print("ABORTED")
    exit()

# Set permissions for good luck.
os.chmod('./tests/.test_temp', stat.S_IRWXU | stat.S_IRGRP | stat.S_IXGRP| \
             stat.S_IROTH | stat.S_IXOTH)

# Then if the compilation succeeded we execute the test.
run_result  = subprocess.run(['./tests/.test_temp'],
                             capture_output=True, text=True)

# Remove all lines which start with [DEBUG] because it can be a heap debug.
# Heap addresses change and thus are inconsistent in testing.
temp = ""
for line in run_result.stdout.splitlines():
    if not line.startswith('[DEBUG]'):
        temp += line + "\n"

run_result = temp

# Optional: Memory leak test.
# If you use this, add 'dump_heap("./tests/core");' to the bottom of main.
"""
heap_result = subprocess.run(['python', './heap.py'], cwd="./tests",
                             capture_output=True, text=True)

if heap_result.returncode != 0:
    print(heap_result.stderr, file=sys.stderr)
    print("Heap procesing failed!", file=sys.stderr)
    print("ABORTED")
    exit()
"""

# If an expected output exists, expect it. Else create the expected resukt
exists = os.path.isfile("./tests/expected.txt")

if not exists:
    test_name = sys.argv[1]

    with open(f'./tests/{test_name}/expected.txt', 'w') as f:
        f.write(run_result)

    print("NEW")
    exit()


with open(f'./tests/expected.txt', 'r') as f:
    expected = f.read()

if expected != run_result:
    test_name = sys.argv[1]

    with open(f'./tests/{test_name}/last_fail.txt', 'w') as f:
        f.write(run_result)

    print("FAIL")
    exit()

# Optional: Memory leak test.
"""
if "True" != heap_result.stdout.strip():
    print("MEMORY LEAK")
    exit()
"""

print("SUCCESS")
exit()
