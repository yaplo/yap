from pathlib import Path
import os
import shutil
import subprocess

BASE   = "./tests"
TEMP   = f"{BASE}/temp"
TESTER = "test.py"

OUTPUT_CODES = ["SUCCESS", "FAIL", "NEW", "ABORTED", "ERROR", "MEMORY LEAK"]

def check_path(path):
    if os.path.exists(path):
        return

    print(f"{path} does not exist!")
    exit(1)

def cleanup():
    check_path(BASE)
    entries = os.listdir(BASE)
    files   = [f for f in entries if os.path.isfile(BASE + '/' + f)]

    for f in files:
        os.remove(BASE + '/' + f)

def copy_test_to_base(test):
    check_path(BASE + '/' + test)
    check_path(BASE)

    path    = BASE + '/' + test
    entries = os.listdir(path)
    files   = [f for f in entries if os.path.isfile(path + '/' + f)]

    for f in files:
        if os.path.exists(BASE + '/' + f):
            print(test)
            print(f"Could not initiate test because {BASE + '/' + f} already exists")
            exit(1)

        shutil.copyfile(path + '/' + f, BASE + '/' + f)

def execute_test(test):
    result = subprocess.run(['python', f'{BASE}/{TESTER}', test],
                            capture_output=True, text=True)
    output = result.stdout.strip()

    if len(result.stderr.strip()) > 0:
        print(f"{test}: {result.stderr.strip()}")
    if output in OUTPUT_CODES:
        return OUTPUT_CODES.index(output)

    return OUTPUT_CODES.index("ERROR")



if __name__ == '__main__':
    check_path(BASE)
    cleanup()
    tests  = os.listdir(BASE)

    if os.path.exists("tests/test"):
        print("tests/test must not exist!")
        exit(1)

    results = [list() for i in range(len(OUTPUT_CODES))]
    success = OUTPUT_CODES.index("SUCCESS")
    test_am = len(tests)

    for test in tests:
        check_path(BASE + '/' + test + '/' + TESTER)

        copy_test_to_base(test)

        result = execute_test(test)
        results[result].append(test)

        cleanup()

    for r in range(len(results)):
        result = results[r]

        if len(result) == 0:
            continue
        if r != success:
            print(f'{OUTPUT_CODES[r]}: {len(result)}/{test_am} - ', end = '')
            print(*result, sep=", ")
        else:
            print(f'{OUTPUT_CODES[r]}: {len(result)}/{test_am}')
