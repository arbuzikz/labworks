# Linux Lab Scripts

Laboratory works for the course "System Programming and Operating System Administration".
All labs are built around one Bash script, `count_files`. It is packaged as RPM and DEB, built in GitHub Actions and in a Jenkins pipeline.

```
count_files.sh              the script (version 2.0)
count-files.conf            configuration file, installed to /etc/count-files.conf
count_files.1               man page
tests/run_tests.sh          functional tests for the script
packaging/rpm/              spec file (Lab 4)
packaging/deb/debian/       debian/ directory (Lab 5)
.github/workflows/          syntax check (Lab 3) and package builds (Lab 6)
jenkins/                    Jenkins in Docker Compose (Lab 7)
Jenkinsfile                 CI/CD pipeline (Lab 8)
```

## Lab 2-3: Bash script and Git

### Description

`count_files.sh` started as the script from the lab instructions: it counted regular files directly in `/etc`. I then extended it:

- the directory is taken from the first argument, `/etc` is the default;
- `-e EXT` counts only files with the extension `EXT` (written with or without the dot);
- `-r` counts recursively in all subdirectories, without it only the directory itself is checked;
- the total size of the counted files is shown in bytes and in human-readable form (`numfmt`).

Changes compared to the lab instructions:

- `find -mindepth 1` is used instead of subtracting 1 from the number of directories. `find` always prints the start directory itself, and `-mindepth 1` skips it.
- Objects are counted with `find ... -printf '.' | wc -c` instead of `wc -l`. A file name can contain a newline, so `wc -l` could count one file twice.
- The options are parsed with `getopts`. Wrong options and a missing value for `-e` end with exit code 2.

### Usage

```bash
./count_files.sh                 # /etc without subdirectories
./count_files.sh -e conf /etc    # only *.conf
./count_files.sh -r /var/log     # recursively, with total size
```

![script](docs/screenshots/lab2-run.png)

### Git: commits, branch and merge

The new options were written in the branch `feature/options`, which was merged into `main` with `git merge --no-ff`. That way the merge commit stays in the history.

```bash
git log --oneline --graph --all
git diff feature/options~2 feature/options -- count_files.sh   # what the branch changed in the script
git show --stat feature/options                                 # last commit of the branch with changed files
```

![git log](docs/screenshots/lab3-git-log.png)
![git diff and show](docs/screenshots/lab3-diff-show.png)

### GitHub Actions: syntax check

`.github/workflows/syntax-check.yml` runs on every push and pull request. It finds all `*.sh` files in the repository and checks each one with `bash -n`, which reads a script without running it. The job fails if at least one file has a syntax error.

![syntax check](docs/screenshots/lab3-actions.png)

## Lab 4: RPM package

### Description

The script is packaged as `count-files` with the spec file `packaging/rpm/count-files.spec`. After installation it works as the `count_files` command. Version 1.0 had only the script. Version 2.0 adds:

- the configuration file `/etc/count-files.conf` with `DEFAULT_DIR`, `RECURSIVE` and `TOP`. It is marked `%config(noreplace)`, so an upgrade does not overwrite user changes;
- the man page `count_files(1)`;
- new options: `-t N` (N largest files), `-q` (only the number, useful in scripts and tests), `-V` (version) and `-h` (help);
- `%pre`: shows whether the package is installed for the first time or upgraded (`$1` is 1 or 2);
- `%post`: updates the man database with `mandb`, prints a hint after the first installation and the new version after an upgrade.

Priority of settings: command-line options, then the configuration file, then the defaults in the script. Another configuration file can be given in `COUNT_FILES_CONF`.

Changes compared to the lab instructions:

- Ubuntu has no `rpm-build` and `rpmdevtools` packages: `rpmbuild` comes with the `rpm` package, and `rpmdev-setuptree` is replaced with `mkdir -p ~/rpmbuild/{BUILD,RPMS,SOURCES,SPECS,SRPMS}`.
- On Ubuntu `rpm -ivh` needs `--nodeps`: `bash` and the other dependencies are installed by dpkg, and the RPM database does not know about them.
- `%` in `%changelog` must be written as `%%`, otherwise rpmbuild tries to expand it as a macro.

### Build

```bash
sudo apt install rpm
mkdir -p ~/rpmbuild/{BUILD,RPMS,SOURCES,SPECS,SRPMS}
mkdir -p ~/rpmbuild/SOURCES/count-files-2.0
cp count_files.sh count-files.conf count_files.1 ~/rpmbuild/SOURCES/count-files-2.0/
cd ~/rpmbuild/SOURCES && tar czvf count-files-2.0.tar.gz count-files-2.0
cp packaging/rpm/count-files.spec ~/rpmbuild/SPECS/
rpmbuild -ba ~/rpmbuild/SPECS/count-files.spec
```

```bash
rpm -qip ~/rpmbuild/RPMS/noarch/count-files-2.0-1.noarch.rpm   # package info
rpm -qlp ~/rpmbuild/RPMS/noarch/count-files-2.0-1.noarch.rpm   # files
rpm -qp --scripts ~/rpmbuild/RPMS/noarch/count-files-2.0-1.noarch.rpm
```

![rpm info](docs/screenshots/lab4-rpm-info.png)

### Install, upgrade, remove

```bash
sudo rpm -ivh --nodeps ~/rpmbuild/RPMS/noarch/count-files-1.0-1.noarch.rpm
sudo rpm -Uvh --nodeps ~/rpmbuild/RPMS/noarch/count-files-2.0-1.noarch.rpm
count_files -r -t 3 /etc
man count_files
sudo rpm -e count-files
```

![install and upgrade](docs/screenshots/lab4-install.png)
![man page](docs/screenshots/lab4-man.png)

## Lab 5: DEB package

### Description

The same program as a DEB package for Debian and Ubuntu. The `debian/` directory is in `packaging/deb/debian/`:

- `control` - package metadata, `Architecture: all`;
- `rules` - installs the script as `/usr/bin/count_files` and the configuration file;
- `count-files.manpages` - the man page is installed by `dh_installman`;
- `changelog`, `copyright`, `source/format`;
- `postinst` - after installation prints the command and the configuration path, after an upgrade prints the old version;
- `prerm` - before removal reminds that the configuration stays until `apt purge`.

Changes compared to the lab instructions:

- `debian/install` is not used. Its second field is a target directory, so `count_files.sh usr/bin/count_files` together with `override_dh_auto_install` fails with `dh_install: error: mkdir debian/count-files/usr/bin/count_files: File exists`.
- The source format is `3.0 (quilt)` instead of `3.0 (native)`. A native package must not have a Debian revision (`-1`), and dpkg-source refuses to build such a source package, which is needed for the PPA.
- `Depends` has only `${misc:Depends}`. `bash`, `coreutils`, `findutils` and `sed` are essential packages, and lintian reports `depends-on-essential-package-without-using-version` for them.
- `debian/compat` is not needed: the debhelper level is set by `debhelper-compat (= 13)` in `Build-Depends`.

### Build and install

```bash
sudo apt install build-essential debhelper
mkdir -p ~/deb-build/count-files-2.0
cp count_files.sh count-files.conf count_files.1 ~/deb-build/count-files-2.0/
cp -r packaging/deb/debian ~/deb-build/count-files-2.0/
cd ~/deb-build/count-files-2.0
dpkg-buildpackage -us -uc -b

dpkg -I ../count-files_2.0-2_all.deb
dpkg -c ../count-files_2.0-2_all.deb
sudo apt install ../count-files_2.0-2_all.deb
count_files -h
```

![deb info](docs/screenshots/lab5-deb-info.png)
![deb install](docs/screenshots/lab5-install.png)

### Configuration file

`/etc/count-files.conf` is installed by `debian/rules`, and `dh_installdeb` marks files in `/etc` as conffiles automatically (`dpkg -I` shows `conffiles`). If the user changed the file and a new version of the package brings a different one, dpkg asks what to do instead of overwriting it. `apt remove` keeps it (package state `rc`), `apt purge` deletes it.

![remove and purge](docs/screenshots/lab5-remove-purge.png)

### PPA on Launchpad

`packaging/deb/ppa-upload.sh` does the PPA upload:

1. creates a GPG key for the address from `Maintainer` (RSA 4096) if there is none and sends it to `keyserver.ubuntu.com`;
2. waits until the key is added to Launchpad (**OpenPGP keys**) and confirmed with the link from the encrypted email Launchpad sends;
3. builds a signed source package with the original tarball (`dpkg-buildpackage -S -sa`). The PPA needs an Ubuntu series as the distribution (`noble` for 24.04) and a version higher than `2.0-2`: `2.0-2~ppa1` would be lower, so `2.0-2ppa1` is used;
4. uploads it with `dput`, and Launchpad builds the binary package on its servers.

Before that, create a Launchpad account with the same email and a PPA named `count-files`.

```bash
sudo apt install gnupg dput
packaging/deb/ppa-upload.sh <launchpad-user>

# after the build on Launchpad
sudo add-apt-repository ppa:<launchpad-user>/count-files
sudo apt install count-files
apt policy count-files
```

![ppa](docs/screenshots/lab5-ppa.png)

### RPM vs DEB

| | RPM | DEB |
|---|---|---|
| Package description | one `.spec` file | several files in `debian/` |
| Metadata | spec header (`Name`, `Version`, `Requires`) | `debian/control` |
| Build steps | `%prep`, `%build`, `%install` | `debian/rules` (make + debhelper) |
| File list | written by hand in `%files` | everything installed into `debian/<package>/` |
| Configuration files | `%config(noreplace)` | files in `/etc` become conffiles automatically |
| Install scripts | `%pre`, `%post`, `%preun`, `%postun` | `preinst`, `postinst`, `prerm`, `postrm` |
| Script argument | number of installed versions (1 install, 2 upgrade, 0 removal) | action name (`configure`, `remove`, `upgrade`) and version |
| Removing config | changed config is saved as `.rpmsave` | `remove` keeps it, `purge` deletes it |
| Build command | `rpmbuild -ba` | `dpkg-buildpackage -b` |
| Linter | `rpmlint` | `lintian` |
| Package name | `count-files-2.0-1.noarch.rpm` | `count-files_2.0-2_all.deb` |
| Personal repository | COPR | PPA |

RPM was faster to start with, because everything is in one file. DEB needs more files and is stricter about formatting (changelog date format, tabs in `rules`, the space before every description line), but debhelper does more automatically: the file list, conffiles and the man page.

## Lab 6: GitHub Actions

### Description

`.github/workflows/build-packages.yml` builds and tests both packages. It runs on push and pull request to `main`, on `v*` tags and manually (**Actions -> Build Packages -> Run workflow**).

```
Test script -> RPM: fedora, el9, el10 | DEB: jammy, noble, bookworm, trixie -> GitHub Release (tags only)
```

The base version is taken from the line `VERSION="2.0"` in `count_files.sh`. A tag `v2.0-3` gives version `2.0` and release `3`, other runs use the run number as the release.

### Script testing job

The `test` job runs before the builds (`needs: test`):

- `bash -n` for the script and the tests;
- `shellcheck`;
- `tests/run_tests.sh` creates a temporary directory with known files (including a name with spaces and a symbolic link) and checks the counts, the extension filter, recursive mode, the total size, the largest file, the configuration file and exit codes.

Every built package is also installed in its container, the tests are run against the installed `count_files`, and the package is removed.

![test job](docs/screenshots/lab6-workflow.png)

### Build matrix

- RPM: `fedora:latest`, `almalinux:9`, `almalinux:10`. The distribution tag is added by `%{?dist}`: `count-files-2.0-3.fc45.noarch.rpm`, `...el9...`, `...el10...`.
- DEB: `ubuntu:22.04`, `ubuntu:24.04`, `debian:12`, `debian:13`. The codename is added to the version: `count-files_2.0-3~noble_all.deb`. The names do not collide in the release, and `~` keeps these versions lower than a plain `2.0-3`.
- `fail-fast: false`, so one failed distribution does not cancel the others.

### Dependency caching

- `actions/cache` saves the downloaded packages, the key is the distribution plus the hash of the spec file or `debian/control`.
- DNF: `keepcache=True` in `/etc/dnf/dnf.conf`; `/var/cache/dnf` (dnf4 in AlmaLinux) and `/var/cache/libdnf5` (dnf5 in Fedora) are cached.
- APT: Docker images contain `/etc/apt/apt.conf.d/docker-clean`, which deletes `.deb` files after installation, so it is removed and `APT::Keep-Downloaded-Packages` is turned on.

![cache](docs/screenshots/lab6-cache.png)

### Releases

The `release` job runs only for `v*` tags, after all builds. It downloads all artifacts into one directory and creates the release with `gh release create` (the GitHub CLI is installed on the runners), attaching all packages and generated release notes. Only this job has `contents: write`, the rest of the workflow has `contents: read`.

```bash
git tag v2.0-1
git push origin v2.0-1
```

![release](docs/screenshots/lab6-release.png)

Changes compared to the lab instructions:

- Fedora 45 uses RPM 6, which refuses to install unsigned packages with `rpm -ivh` (`package ... does not verify: no signature`). The test installation uses `dnf install`, which accepts a local unsigned file and also installs dependencies.
- RPM packages are copied to `dist/` in the workspace before upload, so all artifacts are taken from one place.
- The spec file got the macros `pkg_version` and `pkg_release`, so CI sets the version with `--define` and the spec file does not have to be edited for every build.
- `rpmdevtools` and `devscripts` are not installed: `rpmdev-setuptree` is replaced with `mkdir`, and the DEB build needs only `build-essential` and `debhelper`.

## Lab 7: Jenkins in Docker

### Description

`jenkins/docker-compose.yml` starts:

| Service | What it does |
|---|---|
| `jenkins-master` | Jenkins LTS with plugins from `master/plugins.txt` |
| `jenkins-agent` (`agent-1`) | build agent: `build-essential`, `rpm`, Docker client; labels `linux build docker` |
| `agent-lint` | static analysis agent: `shellcheck`, `lintian`, `rpmlint`; labels `linux lint` |
| `nginx` | HTTPS in front of Jenkins |
| `backup` | daily backup of Jenkins data |

All services are in the `jenkins-net` network. The agents connect to the controller over WebSocket (`JENKINS_WEB_SOCKET=true`), so port 50000 is not needed.

Changes compared to the lab instructions:

- `docker compose` (Compose v2) is used, and the obsolete `version: '3.8'` key is removed.
- The controller image does not install Docker with `get.docker.com`. Builds run on the agents, so only `agent-1` gets the Docker client, copied from the `docker:cli` image, and the socket `/var/run/docker.sock`. `group_add` gives it the host's `docker` group ID from `.env`.
- `-Djenkins.install.runSetupWizard=false` is removed: with it Jenkins starts without an admin user and without security.
- The nodes are described in `casc/jenkins.yaml` (Configuration as Code). The controller has 0 executors.
- `agent-1` has its work directory at the same path in the container and on the host (`${PROJECT_DIR}/data/agent-1`). The pipeline starts build containers with the Docker of the host, and the host can mount only its own paths into them.

### Usage

```bash
cd jenkins
./setup.sh                        # data directories, .env, certificate
docker compose up -d --build jenkins-master nginx backup
docker exec jenkins-master cat /var/jenkins_home/secrets/initialAdminPassword
```

Open `https://localhost`, enter the password, install the suggested plugins and create the admin user. The nodes `agent-1` and `agent-lint` already exist. Create an API token (**user -> Security -> API Token**), write the agent secrets into `.env` and start the agents:

```bash
./get-secrets.sh admin <api-token>
docker compose up -d jenkins-agent agent-lint
docker compose ps
```

![containers](docs/screenshots/lab7-containers.png)

### Additional agents

`agent-1` builds packages and starts Docker containers. `agent-lint` checks scripts and packages: it has no Docker access, only linters. Jobs choose an agent by label (`docker` or `lint`). A new agent needs a Dockerfile, a service in `docker-compose.yml`, a node in `casc/jenkins.yaml` and a secret in `.env`.

![nodes](docs/screenshots/lab7-nodes.png)

### Jenkins data on the host

The named volume is replaced with the bind mount `./data/jenkins_home`. Jobs, builds, users and settings are kept in a normal directory next to `docker-compose.yml`, so they are easy to back up and stay after `docker compose down -v`. The containers run as UID 1000, so `setup.sh` makes `data/` owned by UID 1000.

### Automatic backup

The `backup` container (Alpine) runs `backup/backup.sh` from cron every day at 03:00 Kyiv time (01:00 UTC in the container):

- `data/jenkins_home` is mounted read-only;
- the archive `backups/jenkins_home_<date>_<time>.tar.gz` skips `workspace`, `caches` and `war`, which Jenkins creates again. Of the plugins only the `.jpi` files are kept, and Jenkins unpacks them again on start (about 90 MB with the suggested plugins);
- the archive contains `secret.key` and credentials, so it is created with `umask 077` and owned by UID 1000;
- only the 7 newest archives are kept (`KEEP`), the log is in `backups/backup.log`.

```bash
docker compose exec backup backup.sh    # backup now
docker compose exec backup crontab -l   # schedule
```

Restore:

```bash
docker compose stop jenkins-master
mv data/jenkins_home data/jenkins_home.old && mkdir data/jenkins_home
tar -xzf backups/jenkins_home_<date>_<time>.tar.gz -C data/jenkins_home
docker compose start jenkins-master
```

![backup](docs/screenshots/lab7-backup.png)

### SSL

`setup.sh` creates a self-signed certificate (ECDSA P-256, 365 days) for `localhost` and `127.0.0.1` with `openssl`. nginx:

- redirects `http://localhost` to `https://localhost` (301);
- serves TLS 1.2 and 1.3;
- passes requests to `jenkins-master:8080` with `X-Forwarded-Proto` and `X-Forwarded-Port`, so Jenkins builds `https://` links, and with the `Upgrade`/`Connection` headers for WebSocket.

The Jenkins URL `https://localhost/` is set in `casc/jenkins.yaml`. Port 8080 is published only on `127.0.0.1`. The browser shows a warning on the first visit because the certificate is self-signed.

```bash
curl -I http://localhost          # 301 to https
curl -kI https://localhost/login  # X-Jenkins header, Secure cookie
```

![https](docs/screenshots/lab7-https.png)

## Lab 8: Jenkins Pipeline

### Description

The pipeline is in `Jenkinsfile`. In Jenkins it is the job `count-files-pipeline` (**Pipeline script from SCM**, Git, `https://github.com/arbuzikz/linux-lab-scripts.git`, branch `*/main`, script path `Jenkinsfile`).

```
Checkout -> ShellCheck -> Test Script -> Build (RPM | DEB) -> Check Packages (RPM install | DEB install | lint) -> Publish -> Tag Release
```

- RPM is built in `fedora:latest` and installed in `oraclelinux:8`, DEB is built in `ubuntu:24.04` and installed in `debian:12`. The tests from `tests/run_tests.sh` run against the installed command.
- The Docker stages use `reuseNode true`, so they share the workspace on `agent-1`, and run as root to install packages. In `post` the files are given back to the agent user, otherwise `cleanWs()` could not delete them.
- Packages and reports are archived and fingerprinted, then the workspace is cleaned.

Changes compared to the lab instructions:

- `cleanWs()` is in `post { cleanup }` instead of `always`: `always` runs before `success`, so the packages were deleted before `archiveArtifacts`.
- `agent { label 'docker' }` instead of `agent any`: only `agent-1` has Docker.
- The DEB is compressed with xz (`dh_builddeb -- -Zxz` in `debian/rules`). Ubuntu uses zstd by default, and lintian on Debian reported `malformed-deb-archive`. dpkg in Debian 11 and older cannot read zstd either.
- The test installation uses `dnf install` and `apt-get install ./file.deb`, which also install dependencies.

![pipeline](docs/screenshots/lab8-pipeline.png)

### ShellCheck static analysis

The `ShellCheck` stage runs on `agent-lint`. The full report in gcc format is saved to `shellcheck-report.txt` and archived. `shellcheck -S error` stops the pipeline only on errors, warnings do not. The `Lint Packages` stage checks the built packages with `lintian` and `rpmlint` and archives `lint-report.txt`. `rpm` had to be added to the lint agent, because rpmlint on Debian calls it.

![artifacts](docs/screenshots/lab8-artifacts.png)

### Parallel build of RPM and DEB

`Build RPM` and `Build DEB` run in a `parallel` block, and so do the two installation tests and the package lint. `failFast true` stops the other branches if one fails. The branches use different directories (`build/rpm`, `build/deb`), so they do not overwrite each other's files. The built packages are stashed for `agent-lint`, which has its own workspace.

### Email notifications

Email is sent with the Email Extension plugin. The SMTP server, the account and the recipient are taken from `jenkins/.env` and applied by Configuration as Code (`casc/jenkins.yaml`): the password goes to Jenkins credentials (`smtp`), so it is not stored in the repository. For Gmail:

```
SMTP_USER=<address>@gmail.com
SMTP_PASSWORD=<app password>     # Google account -> Security -> 2-Step Verification -> App passwords
NOTIFY_EMAIL=<recipient>
```

`smtp.gmail.com`, port 465 and SSL are the defaults (`SMTP_HOST`, `SMTP_PORT`, `SMTP_SSL` change them). After editing `.env` run `docker compose up -d jenkins-master` to apply it.

- success: package version, links to the build, the artifacts and the package repository;
- failure: link to the console, the build log is attached.

The screenshot is from a test run with a local SMTP server (Mailpit) in place of Gmail; only the values in `.env` differ.

![email](docs/screenshots/lab8-email.png)

### Publishing packages to a repository

The `Publish` stage runs only for `main`. It copies the packages to `/srv/repo` on `agent-1` (`jenkins/data/repo` on the host), which nginx serves at `https://localhost/repo/`:

- `repo/rpm`: metadata by `createrepo_c --update`;
- `repo/deb`: `Packages`, `Packages.gz` and `Release` by `apt-ftparchive`.

Install from the repository (the certificate is self-signed, so verification is turned off):

```bash
# Debian/Ubuntu
echo 'deb [trusted=yes] https://localhost/repo/deb ./' | sudo tee /etc/apt/sources.list.d/count-files.list
sudo apt -o Acquire::https::Verify-Peer=false update
sudo apt -o Acquire::https::Verify-Peer=false install count-files

# Fedora/RHEL: /etc/yum.repos.d/count-files.repo
[count-files]
name=count-files (Jenkins)
baseurl=https://localhost/repo/rpm
gpgcheck=0
sslverify=0
```

![repo](docs/screenshots/lab8-repo.png)

### Tagging and versioning

The version is `PACKAGE_VERSION` from the Jenkinsfile (`2.0`) + the build number, for example `2.0-5`. The script gets it in `VERSION` (`count_files -V`), RPM gets it through `--define "pkg_version"` and `"pkg_release"` (`count-files-2.0-5.fc45.noarch.rpm`), and DEB gets it through a new `debian/changelog` entry (`count-files_2.0-5_all.deb`). The build is named `#5 v2.0-5`.

With the parameter `RELEASE=true` the stage `Tag Release` creates the tag `v2.0-5` and pushes it with a GitHub token from Jenkins credentials (`github-token`, username + fine-grained token with **Contents: Read and write**). The tag starts the Lab 6 workflow, which builds the packages again and creates a GitHub Release.

![tag](docs/screenshots/lab8-tag.png)

## Author

Mykola Shumar, group PI-241
