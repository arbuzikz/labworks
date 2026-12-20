pipeline {
    agent { label 'docker' }

    options {
        skipDefaultCheckout(true)
        timestamps()
        timeout(time: 30, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '15'))
        disableConcurrentBuilds()
    }

    parameters {
        booleanParam(name: 'RELEASE', defaultValue: false,
                     description: 'Створити тег v<версія> і відправити його на GitHub (GitHub Actions зробить реліз)')
    }

    environment {
        PACKAGE_NAME = 'count-files'
        PACKAGE_VERSION = '2.0'
        REPO_DIR = '/srv/repo'
    }

    stages {
        stage('Checkout') {
            steps {
                script {
                    def scmVars = checkout scm
                    env.GIT_BRANCH = scmVars.GIT_BRANCH
                    env.GIT_URL = scmVars.GIT_URL
                    env.PACKAGE_RELEASE = env.BUILD_NUMBER
                    env.FULL_VERSION = "${env.PACKAGE_VERSION}-${env.PACKAGE_RELEASE}"
                    currentBuild.displayName = "#${env.BUILD_NUMBER} v${env.FULL_VERSION}"
                }
                sh 'ls -la'
            }
        }

        stage('ShellCheck') {
            agent { label 'lint' }
            steps {
                checkout scm
                sh '''
                    shellcheck -f gcc count_files.sh tests/run_tests.sh > shellcheck-report.txt || true
                    cat shellcheck-report.txt
                    shellcheck -S error count_files.sh tests/run_tests.sh
                '''
            }
            post {
                always {
                    archiveArtifacts artifacts: 'shellcheck-report.txt', allowEmptyArchive: true
                }
                cleanup {
                    cleanWs()
                }
            }
        }

        stage('Test Script') {
            steps {
                sh 'bash -n count_files.sh'
                sh 'tests/run_tests.sh ./count_files.sh'
            }
        }

        stage('Build') {
            failFast true
            parallel {
                stage('Build RPM') {
                    agent {
                        docker {
                            image 'fedora:latest'
                            args '-u root'
                            reuseNode true
                        }
                    }
                    steps {
                        sh '''
                            dnf install -y -q rpm-build
                            top=$WORKSPACE/build/rpm
                            src=$PACKAGE_NAME-$PACKAGE_VERSION
                            mkdir -p "$top/SOURCES" "$top/src/$src" dist
                            cp count_files.sh count-files.conf count_files.1 "$top/src/$src/"
                            sed -i "s/^VERSION=.*/VERSION='$FULL_VERSION'/" "$top/src/$src/count_files.sh"
                            tar -czf "$top/SOURCES/$src.tar.gz" -C "$top/src" "$src"
                            rpmbuild -bb packaging/rpm/count-files.spec \
                                --define "_topdir $top" \
                                --define "pkg_version $PACKAGE_VERSION" \
                                --define "pkg_release $PACKAGE_RELEASE"
                            cp "$top"/RPMS/noarch/*.rpm dist/
                        '''
                        stash name: 'rpm', includes: 'dist/*.rpm'
                    }
                    post {
                        always {
                            sh 'chown -R "$(stat -c %u:%g "$WORKSPACE")" "$WORKSPACE"'
                        }
                    }
                }
                stage('Build DEB') {
                    agent {
                        docker {
                            image 'ubuntu:24.04'
                            args '-u root'
                            reuseNode true
                        }
                    }
                    steps {
                        sh '''
                            export DEBIAN_FRONTEND=noninteractive
                            apt-get update -qq
                            apt-get install -y -qq --no-install-recommends build-essential debhelper > /dev/null
                            dir=build/deb/$PACKAGE_NAME-$PACKAGE_VERSION
                            mkdir -p "$dir" dist
                            cp count_files.sh count-files.conf count_files.1 "$dir/"
                            cp -r packaging/deb/debian "$dir/"
                            sed -i "s/^VERSION=.*/VERSION='$FULL_VERSION'/" "$dir/count_files.sh"
                            maintainer=$(sed -n 's/^Maintainer: //p' "$dir/debian/control")
                            cat > build/deb/entry <<EOF
count-files ($FULL_VERSION) unstable; urgency=medium

  * Jenkins build $BUILD_NUMBER.

 -- $maintainer  $(date -R)

EOF
                            cat build/deb/entry "$dir/debian/changelog" > build/deb/changelog
                            mv build/deb/changelog "$dir/debian/changelog"
                            (cd "$dir" && dpkg-buildpackage -us -uc -b)
                            cp build/deb/*.deb dist/
                        '''
                        stash name: 'deb', includes: 'dist/*.deb'
                    }
                    post {
                        always {
                            sh 'chown -R "$(stat -c %u:%g "$WORKSPACE")" "$WORKSPACE"'
                        }
                    }
                }
            }
        }

        stage('Check Packages') {
            failFast true
            parallel {
                stage('Test RPM Installation') {
                    agent {
                        docker {
                            image 'oraclelinux:8'
                            args '-u root'
                            reuseNode true
                        }
                    }
                    steps {
                        sh '''
                            dnf install -y dist/$PACKAGE_NAME-*.rpm
                            count_files -V
                            count_files -r -t 3 /etc
                            tests/run_tests.sh count_files
                            dnf remove -y $PACKAGE_NAME
                        '''
                    }
                }
                stage('Test DEB Installation') {
                    agent {
                        docker {
                            image 'debian:12'
                            args '-u root'
                            reuseNode true
                        }
                    }
                    steps {
                        sh '''
                            apt-get update -qq
                            apt-get install -y ./dist/${PACKAGE_NAME}_*.deb
                            count_files -V
                            count_files -r -t 3 /etc
                            tests/run_tests.sh count_files
                            apt-get purge -y $PACKAGE_NAME
                        '''
                    }
                }
                stage('Lint Packages') {
                    agent { label 'lint' }
                    steps {
                        unstash 'rpm'
                        unstash 'deb'
                        sh '''
                            lintian dist/*.deb | tee lint-report.txt || true
                            rpmlint dist/*.rpm | tee -a lint-report.txt || true
                        '''
                        archiveArtifacts artifacts: 'lint-report.txt', allowEmptyArchive: true
                    }
                    post {
                        cleanup {
                            cleanWs()
                        }
                    }
                }
            }
        }

        stage('Publish') {
            when { expression { env.GIT_BRANCH ==~ /(origin\/)?main/ } }
            steps {
                sh '''
                    mkdir -p "$REPO_DIR/rpm" "$REPO_DIR/deb"
                    cp dist/*.rpm "$REPO_DIR/rpm/"
                    cp dist/*.deb "$REPO_DIR/deb/"
                    createrepo_c --update "$REPO_DIR/rpm"
                    cd "$REPO_DIR/deb"
                    apt-ftparchive packages . > Packages
                    gzip -kf Packages
                    apt-ftparchive release . > Release
                    ls -l "$REPO_DIR/rpm" "$REPO_DIR/deb"
                '''
            }
        }

        stage('Tag Release') {
            when {
                allOf {
                    expression { params.RELEASE }
                    expression { env.GIT_BRANCH ==~ /(origin\/)?main/ }
                }
            }
            steps {
                withCredentials([usernamePassword(credentialsId: 'github-token',
                                                  usernameVariable: 'GIT_USER',
                                                  passwordVariable: 'GIT_TOKEN')]) {
                    sh '''
                        tag="v$FULL_VERSION"
                        git tag "$tag"
                        git push "https://$GIT_USER:$GIT_TOKEN@${GIT_URL#https://}" "$tag"
                        echo "Тег $tag відправлено на GitHub"
                    '''
                }
            }
        }
    }

    post {
        success {
            archiveArtifacts artifacts: 'dist/*.rpm, dist/*.deb', fingerprint: true
            emailext(
                to: '$DEFAULT_RECIPIENTS',
                subject: "[Jenkins] ${env.PACKAGE_NAME} ${env.FULL_VERSION}: збірка #${env.BUILD_NUMBER} успішна",
                mimeType: 'text/html',
                body: """
                    <p>Збірка <b>${env.JOB_NAME} #${env.BUILD_NUMBER}</b> завершилась успішно.</p>
                    <p>Версія пакетів: <b>${env.FULL_VERSION}</b></p>
                    <ul>
                      <li><a href="${env.BUILD_URL}">Збірка</a></li>
                      <li><a href="${env.BUILD_URL}artifact/dist/">Пакети (artifacts)</a></li>
                      <li><a href="https://localhost/repo/">Репозиторій пакетів</a></li>
                    </ul>
                """
            )
        }
        failure {
            emailext(
                to: '$DEFAULT_RECIPIENTS',
                subject: "[Jenkins] ${env.PACKAGE_NAME}: збірка #${env.BUILD_NUMBER} НЕ вдалася",
                mimeType: 'text/html',
                attachLog: true,
                body: """
                    <p>Збірка <b>${env.JOB_NAME} #${env.BUILD_NUMBER}</b> завершилась з помилкою.</p>
                    <p><a href="${env.BUILD_URL}console">Лог збірки</a> (також у вкладенні)</p>
                """
            )
        }
        cleanup {
            cleanWs()
        }
    }
}
