#!/usr/bin/env python3

import sys
import os
import shutil
import subprocess
import stat
import json
import re

argc = len(sys.argv)

VERSION_NUMBER = 1.0
VERSION_NAME   = "Tram"

DATA_PATH    =  os.path.expanduser("~/.local/share/yap")
CHECK_DIRS   = [os.path.expanduser("~/.local/bin/"), \
                os.path.expanduser("~/.local/share/")]

PATH_LIB      = DATA_PATH  + '/lib'
PATH_YAP      = DATA_PATH  + '/yap'
PATH_YASCL    = DATA_PATH  + '/yascl'
PATH_YLIB     = PATH_YASCL + '/lib'
PATH_TEST_DIR = PATH_YAP + '/test'

PATH_TEST_PY  = PATH_YAP   + '/test.py'
PATH_YAP_EXE  = PATH_YAP   + '/yap'
PATH_LIBS_TXT = PATH_YAP   + '/libs.txt'
PATH_COMP     = PATH_YASCL + '/yascl'

PATH_TEST_HEAP_PY  = PATH_TEST_DIR + '/heap.py'
PATH_TEST_TEST_PY  = PATH_TEST_DIR + '/test.py'
PATH_TEST_TEST_YAP = PATH_TEST_DIR + '/test.yap'

INSTALL_FROM = PATH_YAP + '/yap'
INSTALL_TO   = os.path.expanduser("~/.local/bin/yap")

INSTALLED_DIRS  = [PATH_YAP,  PATH_YASCL, PATH_COMP, PATH_LIB, PATH_YLIB, \
                   PATH_TEST_DIR]

INSTALLED_FILES = [PATH_COMP, PATH_TEST_PY, PATH_YAP_EXE, PATH_LIBS_TXT, \
                   PATH_TEST_HEAP_PY, PATH_TEST_TEST_PY, PATH_TEST_TEST_YAP]

GITHUB_YASCL = "https://github.com/yaplo/yascl.git"
GITHUB_YAP   = "https://github.com/yaplo/yap.git"


FORBIDDEN_PROJECT_NAMES = ["lib", "tests", "makefile", "test.py", "yap", "yascl", ""]


explanation = f"""
- v[ersion]:             Prints the current version name.

- i[nstall]:             Installs yap to {INSTALL_TO} and {DATA_PATH}.

- uni[nstall]:           Uninstalls yap.

- upd[ate]:              Updates yap and internal yascl.

- p[roject] NAME [TEST]: Creates a yap project in the current directory with
                         optional test tools.

- project_update / pu:   Reinstalls yap packages in the current project and
                         updates the standard library and compiler in yap and in
                         the project.

- pac[kage] NAME:        Adds the package to dependencies and does pu.

- rm[package] NAME:      Removes a package from dependencies and does
                         project_update.
""".strip()

EMPTY_MAIN = \
"""use "lib/debug.yap"

fn main()
{
    print("Hello World!\\n");
}

"""

def MAKE_FILE_TEMP(name):
    return f"""
.PHONY: run
run:
\t./yascl {name}/{name}.yap
"""

def MAKE_FILE_TEMP_TEST(name):
    return f"""
.PHONY: run test
run:
\t./yascl {name}/{name}.yap
test:
\tpython3 test.py
"""

# Helpers
def check_commands():
    result = subprocess.run(['git', '--version'], \
                            capture_output=True, text=True)

    if result.returncode != 0:
        print("Git seems to be not installed.")
        exit(1)

def check_installed():
    for d in INSTALLED_DIRS:
        if os.path.exists(d):
            continue
        print(f"YASCL doesn't seem installed: {d} does not exist!")
        print("Use 'yap install' to install / reinstall.")
        exit(1)


def check_dirs():
    for d in CHECK_DIRS:
        if os.path.isdir(d):
            continue
        os.makedirs(d)
        print(f"Created {d}.")

def crash_cli():
    print(explanation)
    exit(1)

def create_symlink(what, where):
    if not os.path.exists(what):
        print(f"Cannot symlink to {what} because it does not exist.")
        exit(1)

    os.symlink(what, where)
    print(f"Symlinked {what} to {where}.")

def remove_file(path):
    os.remove(path)
    print(f"Removed {path}.")

def remove_file_confirm(path, message):
    print(message)

    overwrite = input("Type 'yes' to remove: ")

    if overwrite != 'yes':
        exit(1)

    remove_file(path)

def remove_dir(path):
    shutil.rmtree(path)
    print(f"Removed {path}.")

def remove_dir_confirm(path, message):
    print(message)
    i = input("Type 'yes' to remove the directory: ")

    if i != 'yes':
        exit(1)

    remove_dir(path)

def make_dir(path):
    os.makedirs(path)
    print(f"Created {path}.")

def clone(link, where):
    if os.path.islink(where):
        remove_file_confirm(where, f"Trying to clone {link} to {where}." + \
                           f"But {where} is a file.")
    if os.path.isdir(where):
        remove_dir_confirm(where, f"Trying to clone {link} to {where}." + \
                           f"But {where} already exists.")
    if os.path.isfile(where):
        remove_file_confirm(where, f"Trying to clone {link} to {where}." + \
                           f"But {where} is a file.")

    if os.path.exists(where):
        print(f"{where} already exists but is not a file or a directory!")
        exit(1)

    print(f"Cloning {link} to {where}.")
    result = subprocess.run(['git', 'clone', link, where], \
                            capture_output=True, text=True)
    if result.returncode != 0:
        print("Git failed!")
        print(result.stderr)
        exit(1)

    print(f"Cloned {link} to {where}.")

def pull(path):
    print(f"Pulling in {path}.")
    result = subprocess.run(['git', 'pull'], cwd=path, \
                            capture_output=True, text=True)
    if result.returncode != 0:
        print("Git failed!")
        print(result.stderr)
        exit(1)

    if result.stdout.strip() == "Already up to date.":
        print(f"{path} was already up to date.")
    else:
        print(result.stdout)
        print(f"Pulled in {path}.")

def write_file(path, content):
    with open(path, "w") as f:
        f.write(content)
    print(f"Wrote {len(content)} characters to {path}.")

def copy_file(what, where):
    shutil.copy(what, where)
    print(f"Copied {what} to {where}.")

def copy_dir(what, where):
    shutil.copytree(what, where)
    print(f"Copied directory {what} to {where}.")

def make_executable(what):
    os.chmod(what, stat.S_IRWXU | stat.S_IRGRP | stat.S_IXGRP| \
             stat.S_IROTH | stat.S_IXOTH)

    print(f"Set the permissions of {what} (or symlink destination) to rwxr-xr-x.")

def version():
    if argc != 2:
        crash_cli()

    print(f'V{VERSION_NUMBER} - "{VERSION_NAME}"')

def install_exe():
    if not os.path.isfile(INSTALL_FROM):
        print("yap not found.")
        exit(1)

    if os.path.isdir(INSTALL_TO):
        print(f"{INSTALL_TO} is a directory!")
        exit(1)

    if os.path.isfile(INSTALL_TO):
        remove_file_confirm(INSTALL_TO, \
            f"A file is already present at {INSTALL_TO}")

    create_symlink(INSTALL_FROM, INSTALL_TO)

    make_executable(INSTALL_TO)

def compile_yascl():
    print("Compiling YASCL.")
    result = subprocess.run(['make'], cwd=PATH_YASCL, \
                            capture_output=True, text=True)
    if result.returncode != 0:
        print("YASCL makefile failed. Installation canceled!")
        print(result.stderr)
        exit(1)

    print("Compiled YASCL.")

def install_data():
    if os.path.isfile(DATA_PATH):
        remove_file_confirm(DATA_PATH, f"{DATA_PATH} is a file.")

    if os.path.isdir(DATA_PATH):
        remove_dir_confirm(DATA_PATH, f"{DATA_PATH} is already there.")

    make_dir(DATA_PATH)

    clone(GITHUB_YASCL, PATH_YASCL)
    clone(GITHUB_YAP,   PATH_YAP)

    compile_yascl()

    make_dir(PATH_LIB)

def install():
    if argc != 2:
        crash_cli()

    check_dirs()

    install_data()
    install_exe()

    print("Installation done :3")


def uninstall():
    expected = "I'm a bad boy"

    i = input(f"Please enter \"{expected}\" to uninstall: ")

    if i != expected:
        print("Uninstall canceled.")
        exit(1)

    check_installed()

    if os.path.isfile(INSTALL_TO):
        remove_file(INSTALL_TO)
    if os.path.islink(INSTALL_TO):
        os.unlink(INSTALL_TO)
        print(f"Unlinked {INSTALL_TO}.")

    remove_dir(DATA_PATH)

    print(f"You are indeed a baaad boy.")


def update():
    if argc != 2:
        crash_cli()

    update_yap()


def update_yap():
    print("Updating the package manager.")

    yap_path = PATH_YAP + '/yap'

    if not os.path.isfile(yap_path):
        print(f"Found no yap at {yap_path}!")
        exit(1)

    with open(yap_path) as f:
        old = f.read()

    pull(PATH_YAP)

    with open(yap_path) as f:
        new = f.read()

    if new != old:
        print("The package manager was updated.")
        print("Restarting with the new package manager.", flush=True)
        os.execv(sys.executable, [sys.executable, yap_path, *sys.argv[1:]])

    pull(PATH_YASCL)
    compile_yascl()

    print("Updated yap!")

def project_update():
    if argc != 2:
        crash_cli()

    check_project()

    check_installed()
    update_yap()

    remove_file("yascl")
    copy_file(PATH_COMP, "yascl")
    make_executable("yascl")

    remove_dir("lib/")
    copy_dir(PATH_YLIB, "lib/")

    reload_dependencies()


def parse_libs():
    names = []
    links = []

    with open(PATH_LIBS_TXT, 'r') as f:
        lines = f.readlines()

    for l in range(len(lines)):
        line = lines[l].strip()

        if len(line) == 0:
            continue

        split = line.split()

        if len(split) != 2:
            print(f"{PATH_LIBS_TXT} is malformed (Line: {l + 1})!")
            exit(1)

        names.append(split[0])
        links.append(split[1])

    return (names, links)

def check_package_exists(name):
    (names, links) = parse_libs()

    if not name in names:
        print(f"Unknown package: '{name}'.")
        exit(1)

def check_package_dir(name):
    if not ( \
        os.path.isfile(PATH_LIB + f'/{name}/yap') or \
        os.path.isdir(PATH_LIB + f'/{name}/{name}') \
    ):
        print(f"Package {name} is malformed!")
        exit(1)

def clone_package(name):
    (names, links) = parse_libs()

    check_package_exists(name)

    index = names.index(name)
    link  = links[index]

    clone(link, PATH_LIB + f'/{name}')
    check_package_dir(name)

def install_dependency(dep, installed):
    if dep in installed:
        return

    install_package(dep)

    if os.path.exists(f"{dep}/"):
        print(f"{dep}/ already exists. This should not be possible.\n" + \
               "If you did not mess with the files please report this.")
        exit(1)

    lib_path = f"{PATH_LIB}/{dep}/{dep}"
    if not os.path.exists(lib_path):
        print(f"{lib_path} does not exist. The package was not installed correctly.")
        exit(1)

    copy_dir(lib_path, f"{dep}/")

    installed.add(dep)

    yap_path = f"{PATH_LIB}/{dep}/yap"
    if not os.path.isfile(yap_path):
        print(f"{yap_path} not found!")
        exit(1)

    yap = load_yap_file(yap_path)
    deps = yap["dependencies"]

    for d in deps:
        install_dependency(d, installed)

def reload_dependencies():
    print("Reloading all dependencies.")
    yap = load_yap_file("yap")
    deps = yap["dependencies"]
    dirs = yap["directories"]

    print("Removing libraries from project.")
    for d in dirs:
        remove_dir(d)

    installed = set()

    print("Installing dependencies")
    for dep in deps:
        install_dependency(dep, installed)

    dirs = list(installed)

    write_yap_file(list(set(deps)), list(set(dirs)), "yap")
    print("Reloaded all dependencies.")


def install_package(name):
    path = PATH_LIB + f'/{name}' + f'/{name}'
    if not os.path.exists(path):
        clone_package(name)

    else:
        pull(f"{PATH_LIB}/{name}")

    if not os.path.exists(path):
        print("Failed path installation.")
        exit(1)

def check_project():
    if not os.path.isfile("yap"):
        print("You are not in a yap project directory.")
        exit(1)

def package():
    if argc != 3:
        crash_cli()

    check_project()

    check_installed()
    update_yap()

    name = sys.argv[2]
    check_package_exists(name)

    yap = load_yap_file("yap")
    deps = yap["dependencies"]
    dirs = yap["directories"]

    deps.append(name)

    write_yap_file(list(set(deps)), list(set(dirs)), "yap")

    reload_dependencies()

def rm_package():
    if argc != 3:
        crash_cli()

    name = sys.argv[2]

    check_project()
    check_installed()

    yap = load_yap_file("yap")
    deps = yap["dependencies"]
    dirs = yap["directories"]

    if not name in dirs:
        print(f"Package {name} is not installed.")
        exit(1)

    if not name in deps:
        print(f"Cannot remove {name} as it is not a direct dependency of the project.")

        dependent_on_name = []
        for d in dirs:
            if d == name:
                continue

            yap_path = f"{PATH_LIB}/{d}/yap"

            if not os.path.isfile(yap_path):
                print(f"{yap_path} is not there. The library was externaly mangled with.")
                print(f"A reinstall is recommended.")
                exit(1)

            y = load_yap_file(yap_path)
            if name in y["dependencies"]:
                dependent_on_name.append(d)

        print("It is a dependency of ", end='')
        print(*dependent_on_name, sep = ', ', end = '')
        print('.')
        exit(1)

    deps.remove(name)

    write_yap_file(list(set(deps)), list(set(dirs)), "yap")

    reload_dependencies()

def create_test():
    if os.path.isdir("tests"):
        remove_dir_confirm("tests", "tests directory already exists.")
    if os.path.isfile("tests"):
        remove_dir_confirm("tests", "tests directory is a file.")
    if os.path.exists("tests"):
        print("Something exists at ./tests but is not a file or a dir.")
        exit(1)

    make_dir("tests")

    copy_file(PATH_TEST_PY, "test.py")

    copy_dir(PATH_TEST_DIR, "tests/example-test")


def write_yap_file(deps, dirs, path):
    d = {
            "dependencies" : deps,
            "directories"  : dirs,
            "version"      : VERSION_NUMBER
        }

    write_file(path, json.dumps(d, indent=4))

def load_yap_file(path):
    with open(path) as f:
        text = f.read()
    return json.loads(text)

def project():
    check_installed()

    if argc < 3 or argc > 4:
        crash_cli()

    p_name = sys.argv[2]

    if p_name.lower() in FORBIDDEN_PROJECT_NAMES:
        print(f"{p_name} is not allowed as a project name.")
        exit(1)

    if not bool(re.match("^[A-Za-z0-9_-]*$", p_name)):
        print(f"A project name must be alphanumeric / contain underscores.")
        exit(1)

    test = False
    if argc == 4:
        if sys.argv[3] != "TEST":
            crash_cli()
        test = True

    for f in os.listdir("./"):
        if not f.startswith('.'):
            print("Cannot create a project in a non-empty folder!")
            exit(1)

    if test:
        create_test()
        write_file("makefile", MAKE_FILE_TEMP_TEST(p_name))
    else:
        write_file("makefile", MAKE_FILE_TEMP(p_name))


    copy_file(PATH_COMP, "yascl")
    make_executable("yascl")

    write_yap_file([], [], "yap")

    make_dir(p_name)

    write_file(f"{p_name}/{p_name}.yap", EMPTY_MAIN)

    copy_dir(PATH_YLIB, "lib/")


if __name__ == '__main__':
    if argc < 2:
        crash_cli()

    check_commands()

    cmd = sys.argv[1]

    commands = {                            \
        "version"        : version,         \
        "v"              : version,         \
        "install"        : install,         \
        "i"              : install,         \
        "update"         : update,          \
        "upd"            : update,          \
        "package"        : package,         \
        "pac"            : package,         \
        "project"        : project,         \
        "p"              : project,         \
        "uninstall"      : uninstall,       \
        "uni"            : uninstall,       \
        "rmpackage"      : rm_package,      \
        "rm"             : rm_package,      \
        "project_update" : project_update,  \
        "pu"             : project_update,  \
    }

    if not cmd in commands:
        crash_cli()

    commands[cmd]()
