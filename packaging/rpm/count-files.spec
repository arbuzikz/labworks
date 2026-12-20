Name:           count-files
Version:        1.0
Release:        1%{?dist}
Summary:        Script to count files in a directory

License:        MIT
URL:            https://github.com/arbuzikz/linux-lab-scripts
Source0:        %{name}-%{version}.tar.gz
BuildArch:      noarch

Requires:       bash
Requires:       coreutils
Requires:       findutils
Requires:       gawk

%description
A Bash script that counts regular files, directories and symbolic links
in a directory (/etc by default). It can count recursively, count only
files with a given extension and show the total size of the files.

%prep
%setup -q

%install
mkdir -p %{buildroot}%{_bindir}
install -m 755 count_files.sh %{buildroot}%{_bindir}/count_files

%files
%{_bindir}/count_files

%changelog
* Sun Dec 20 2026 Mykola Shumar <mykola_user_username@stu.cn.ua> - 1.0-1
- Initial package release
