#!/usr/bin/env python3

import sys
import os
import shutil
import subprocess
import stat
import json
import re

argc = len(sys.argv)


VERSION_NUMBER = 2.2
VERSION_NAME   = "Not very opsec"

DATA_PATH    =  os.path.expanduser("~/.local/share/yap")
CHECK_DIRS   = [os.path.expanduser("~/.local/bin/"), \
                os.path.expanduser("~/.local/share/")]

LIBRARY_BU_PATH = "./.temp_yap_lib_backup"

PROJECT_FILE = "yapfile"
GITIGNORE = ".gitignore"

PATH_LIB      = DATA_PATH  + '/lib'
PATH_YAP      = DATA_PATH  + '/yap'
PATH_YASCL    = DATA_PATH  + '/yascl'
PATH_YLIB     = PATH_YASCL + '/lib'
PATH_TEST_DIR = PATH_YAP   + '/test'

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
v[ersion]:             Prints the current version name.

i[nstall]:             Installs yap to ~/.local/bin/yap and ~/.local/share/yap/.

uni[nstall]:           Uninstalls yap.

upd[ate]:              Updates yap and internal yascl.

d[ependencies]:        Lists the dependencies of the current project.

p[roject] NAME [TEST]: Creates a yap project in the current directory with
                       optional test tools.

gitignore:             Creates a gitignore for /yascl and /lib in current dir.

project_update / pu:   Reinstalls yap packages in the current project and
                       updates the standard library and compiler in yap and in
                       the project.

pac[kage] NAME:        Adds the package to dependencies and does pu.

rm[package] NAME:      Removes a package from dependencies and does
                       project_update.

c[ustom] LINK NAME:    Adds a custom package to dependencies from a git link.

rmc[ustom] LINK NAME:  Removes a custom package with it's link.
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

    yap = load_yap_file(PROJECT_FILE)
    deps = yap["dependencies"]
    dirs = yap["directories"]
    cust = yap["custom"]

    remove_file("yascl")
    copy_file(PATH_COMP, "yascl")
    make_executable("yascl")

    remove_dir("lib/")
    copy_dir(PATH_YLIB, "lib/")

    reload_dependencies(deps, dirs, cust)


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
        os.path.isfile(PATH_LIB + f'/{name}/{PROJECT_FILE}') or \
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
    if f"custom:{dep}" in installed:
        print(f"Could not install yascl package {dep} because the name " + \
              f"overlaps with an installed custom package.")
        exit(1)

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

    yap_path = f"{PATH_LIB}/{dep}/{PROJECT_FILE}"
    if not os.path.isfile(yap_path):
        print(f"{yap_path} not found!")
        exit(1)

    yap    = load_yap_file(yap_path)
    deps   = yap["dependencies"]
    custom = yap["custom"]

    for d in deps:
        install_dependency(d, installed)

    for c in custom:
        install_custom(c, installed)


def install_custom(custom, installed):
    dep  = custom["name"]
    link = custom["link"]

    if dep in installed:
        print(f"Could not install custom package {dep} because the name " + \
              f"overlaps with an installed yascl package.")
        exit(1)

    if f"custom:{dep}" in installed:
        print(f"Could not install custom package {dep} because the name " + \
              f"overlaps with a different custom package.")
        exit(1)

    if link in installed:
        return

    installed.add(link)
    installed.add(f"custom:{dep}")

    temp_custom_path = f".temp-custom-package"
    if os.path.exists(temp_custom_path):
        remove_dir_confirm(temp_custom_path, \
            f"Temporary {temp_custom_path} already exists.")

    clone(custom["link"], temp_custom_path)

    if os.path.exists(f"{dep}/"):
        print(f"{dep}/ already exists. This should not be possible.\n"   + \
               "If you did not mess with the files or messed up custom " + \
               "packages, please report this.")
        exit(1)

    lib_path = f"{temp_custom_path}/{dep}"
    if not os.path.isdir(lib_path):
        print(f"Custom package {lib_path} is installed incorrectly.")
        print(f"{lib_path} does not exist")
        exit(1)

    copy_dir(lib_path, f"{dep}/")

    yap_path = f"{temp_custom_path}/{PROJECT_FILE}"
    if not os.path.isfile(yap_path):
        print(f"{yap_path} not found!")
        exit(1)

    yap    = load_yap_file(yap_path)
    deps   = yap["dependencies"]
    custom = yap["custom"]
    remove_dir(temp_custom_path)

    for d in deps:
        install_dependency(d, installed)

    for c in custom:
        install_custom(c, installed)


def reload_dependencies(deps_bu, dirs_bu, cust_bu):
    if os.path.isdir(LIBRARY_BU_PATH):
        remove_dir_confirm(LIBRARY_BU_PATH, \
            f"Temporary back up folder {LIBRARY_BU_PATH} already exists.")
    if os.path.isfile(LIBRARY_BU_PATH):
        remove_file_confirm(LIBRARY_BU_PATH,
                f"{LIBRARY_BU_PATH} is where yap needs a folder.")

    make_dir(LIBRARY_BU_PATH)

    yap = load_yap_file(PROJECT_FILE)
    deps = yap["dependencies"]
    dirs = yap["directories"]
    cust = yap["custom"]

    for d in dirs:
        if not os.path.isdir(d):
            print("The current project is in a broken state!")
            print(f"Directory {d} is managed by yap but does not exist!")
            exit(1)

        copy_dir(d, LIBRARY_BU_PATH + '/' + d)

    try:
        print("Reloading all dependencies.")

        print("Removing libraries from project.")
        for d in dirs:
            remove_dir(d)

        installed = set()

        print("Installing dependencies")
        for dep in deps:
            install_dependency(dep, installed)

        for c in cust:
            install_custom(c, installed)

        dirs = list(installed)

        write_yap_file(list(set(deps)), list(set(dirs)), list(cust), PROJECT_FILE)
        remove_dir(LIBRARY_BU_PATH)
        print("Reloaded all dependencies.")

    except:
        print("Reloading dependencies failed.")
        print("Rewritting old yapfile.")

        write_yap_file(list(set(deps_bu)), list(set(dirs_bu)), list(cust_bu), PROJECT_FILE)

        print("Restoring old libraries.")
        for d in os.listdir(LIBRARY_BU_PATH):
            name = d
            d    = LIBRARY_BU_PATH + '/' + d

            if not os.path.isdir(d):
                print(f"{d} is not a directory and is in the backup folder!")
                remove_file_confirm(d)

            if os.path.isdir(name):
                remove_dir(name)
            else:
                print(f"{name} exists but is not a directory but was a " +
                      "directory at the time of the backup!.")
                exit(1)

            copy_dir(d, name)

        remove_dir(LIBRARY_BU_PATH)
        print("Gracefully failed to reload all dependencies.")
        exit(1)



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
    if not os.path.isfile(PROJECT_FILE):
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

    yap    = load_yap_file(PROJECT_FILE)
    deps   = yap["dependencies"]
    dirs   = yap["directories"]
    custom = yap["custom"]

    deps_bu = deps.copy()
    dirs_bu = dirs.copy()
    cust_bu = custom.copy()

    deps.append(name)

    write_yap_file(list(set(deps)), list(set(dirs)), list(custom), \
                   PROJECT_FILE)

    reload_dependencies(deps_bu, dirs_bu, cust_bu)

def rm_package():
    if argc != 3:
        crash_cli()

    name = sys.argv[2]

    check_project()
    check_installed()

    yap    = load_yap_file(PROJECT_FILE)
    deps   = yap["dependencies"]
    dirs   = yap["directories"]
    custom = yap["custom"]

    deps_bu = deps.copy()
    dirs_bu = dirs.copy()
    cust_bu = custom.copy()

    if not name in dirs:
        print(f"Package {name} is not installed.")
        exit(1)

    if not name in deps:
        print(f"Cannot remove {name} as it is not a direct dependency of the project.")

        dependent_on_name = []
        for d in dirs:
            if d == name:
                continue

            yap_path = f"{PATH_LIB}/{d}/{PROJECT_FILE}"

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

    write_yap_file(list(set(deps)), list(set(dirs)), list(custom), PROJECT_FILE)

    reload_dependencies(deps_bu, dirs_bu, cust_bu)


def custom_package():
    if argc != 4:
        crash_cli()

    check_project()

    check_installed()
    update_yap()

    link = sys.argv[2]
    name = sys.argv[3]
    check_package_exists(name)

    yap    = load_yap_file(PROJECT_FILE)
    deps   = yap["dependencies"]
    dirs   = yap["directories"]
    custom = yap["custom"]

    deps_bu = deps.copy()
    dirs_bu = dirs.copy()
    cust_bu = custom.copy()

    m = {"link" : link, "name" : name}

    custom.append(m)

    write_yap_file(list(set(deps)), list(set(dirs)), list(custom), \
                   PROJECT_FILE)

    reload_dependencies(deps_bu, dirs_bu, cust_bu)


def rm_custom():
    if argc != 3:
        crash_cli()

    name = sys.argv[2]

    check_project()
    check_installed()

    yap    = load_yap_file(PROJECT_FILE)
    deps   = yap["dependencies"]
    dirs   = yap["directories"]
    custom = yap["custom"]

    deps_bu = deps.copy()
    dirs_bu = dirs.copy()
    cust_bu = custom.copy()

    found = False
    for element in custom:
        if element["name"] == name:
            found = True
            custom.remove(element)
            break

    if not found:
        print(f"Custom {name} is not there.")
        exit(1)

    write_yap_file(list(set(deps)), list(set(dirs)), list(custom), PROJECT_FILE)

    reload_dependencies(deps_bu, dirs_bu, cust_bu)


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


def write_yap_file(deps, dirs, custom, path):
    temp = []
    for c in dirs:
        if c.startswith("custom:"):
            temp.append(c[7:])
            continue

        if ("." in c) or ("/" in c) or (":" in c):
            continue

        temp.append(c)

    d = {
            "dependencies" : deps,
            "directories"  : temp,
            "custom"       : custom,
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

    write_yap_file([], [], [], PROJECT_FILE)

    make_dir(p_name)

    write_file(f"{p_name}/{p_name}.yap", EMPTY_MAIN)

    copy_dir(PATH_YLIB, "lib/")

def dependencies_helper(to_print, title):
    if len(to_print) == 0:
        print(f"No {title.lower()}.")
    else:
        print(f"{title}:")
        for d in to_print:
            print(f"- {d}")

def dependencies():
    check_project()

    dep_file = load_yap_file(PROJECT_FILE)

    deps = set(dep_file["dependencies"])
    dirs = set(dep_file["directories"])

    dirs = dirs - deps

    cust = dep_file["custom"]
    temp = []

    for c in cust:
        temp.append(c["name"])

    cust = temp

    dependencies_helper(deps, "Direct dependencies")
    dependencies_helper(cust, "Custom dependencies")
    dependencies_helper(dirs, "Managed dependencies")


def gitignore():
    if os.path.exists(GITIGNORE):
        print(f"{GITIGNORE} already exists!")
        exit(1)

    write_file(GITIGNORE, """
/yascl
/lib
    """.strip())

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
        "dependencies"   : dependencies,    \
        "d"              : dependencies,    \
        "custom"         : custom_package,  \
        "c"              : custom_package,  \
        "rmc"            : rm_custom,       \
        "rmcustom"       : rm_custom,       \
        "gitignore"      : gitignore,       \
    }

    if not cmd in commands:
        crash_cli()

    commands[cmd]()
