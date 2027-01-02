# yap
###### YASCL affiliated Package-Project-Manager

### Installation
Download the latest [release](https://github.com/yaplo/yap/releases/), make
it executable (```chmod +x ./yap```) and run ```./yap i``` as the desired
user. yap is installed to ```~/.local/bin/yap``` and ```~/.local/share/yap/```.
You may need to add ```~/.local/bin/``` to PATH.

### CLI
```
v[ersion]:             Prints the current version name.

i[nstall]:             Installs yap to ~/.local/bin/yap and ~/.local/share/yap/.

uni[nstall]:           Uninstalls yap.

upd[ate]:              Updates yap and internal yascl. Does pu if in a yap dir.

d[ependencies]:        Lists the dependencies of the current project.

doc PATH               Creates a HTML documentation from all files recursively.

p[roject] NAME [TEST]: Creates a yap project in the current directory with
                       optional test tools.

gitignore:             Creates a gitignore for /yascl and /lib in current dir.

project_update / pu:   Reinstalls yap packages in the current project and
                       updates the standard library and compiler in yap and in
                       the project.

pac[kage] NAME:        Does pu and installs a package from the official list.

pac[kage] LINK:        Does pu and installs a package from a git link.

rm[package] NAME:      Removes a package from dependencies and does
                       project_update.
```

### yap tests
#### simple tests
To create a simple test, simply copy the example test dir and adjust it to your
needs. The example test compiles and runs ```test.yap``` and compares the stdout
to an expected value from ```expected.txt```.
If ```expected.txt``` does not exist, it creates one from the output of the
program.

You can also add ```dump_heap("./tests/core");``` to the bottom of your
```fn main()``` and uncomment the memory leak logic in ```test.py``` to test
for memory leaks.

#### custom tests
The tester script copies everything from your test directory into ```tests/```
and executes ```tests/test.py```. In this test file you must print one of the
OUTPUT_CODES in stdout that you defined / are predefined in the tester python
script.

You can pass an error message by writing into stderr.

### Pulling projects
If you install a project from online, you first have to do a pu!

### Packages
If you want to create a package, here is how:

1. Your project must have a yap dependency file in the root directory.
Having the whole project as a yap project is recommended.
2. All of the to-be-included code must be located in a directory called the same
as your project.
3. All of your dependencies must be yap-dependencies or located in the code
folder.
4. If you have a project and you want to break backwards-compatibility, please
create a new repo to avoid old applications not working. The only exception
should be fixing bugs or changing behaviour where it was previously undefined.
5. Package names must be alphanumeric / only contain underscores.
6. Links to packages must not contain whitespaces.
7. Contact me at projects-cdev@proton.mail with a github link
to get added to the package list.

#### Package structure
```
my-project
- yapfile
- my_project <- here is all the source code
- my_project/my_project.yap <- the "header" of your project.
- all other files are ignored / unused by the package manager
```
### Disclaimer
I do not guarantee that the packages are safe. I recommend taking a look at
what you've installed before compiling.
