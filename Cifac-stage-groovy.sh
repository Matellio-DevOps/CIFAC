// CIFAC stage (Yii2 advanced) — deploy via Publish Over SSH, same style as freeDperception
// Change the 4 values below to match your server.
def APP_DIR  = '/var/www/html/php/cifac-stage'          // project folder on the server (git clone lives here)
def BRANCH   = 'stage'                                   // branch to deploy
def SSH_KEY  = '/home/ubuntu/.ssh/id_rsa_akashsharma'    // key used for git pull on the server
def PHP_FPM  = 'php8.3-fpm'                              // set to '' if you use Apache mod_php

pipeline {
	agent any
	stages {
		stage('Build') {
			steps {
				sshPublisher(publishers: [sshPublisherDesc(configName: 'General-Server', transfers: [sshTransfer(cleanRemote: false, excludes: '',
					execCommand: """
						set -e
						eval "\$(ssh-agent -s)" && ssh-add ${SSH_KEY}
						cd ${APP_DIR}
						git reset --hard
						git pull origin ${BRANCH}
						composer install --no-interaction --prefer-dist --no-dev --optimize-autoloader
						php init --env=Production --overwrite=n
						chmod +x yii
					""",
					execTimeout: 600000, flatten: false, makeEmptyDirs: false, noDefaultExcludes: false, patternSeparator: '[, ]+', remoteDirectory: '', remoteDirectorySDF: false, removePrefix: '', sourceFiles: '')], usePromotionTimestamp: false, useWorkspaceInPromotion: false, verbose: true)])
			}
		}

		stage('Migration') {
			steps {
				sshPublisher(publishers: [sshPublisherDesc(configName: 'General-Server', transfers: [sshTransfer(cleanRemote: false, excludes: '',
					execCommand: """
						set -e
						cd ${APP_DIR}
						php yii migrate --migrationPath=@yii/rbac/migrations/ --interactive=0
						php yii migrate --interactive=0
					""",
					execTimeout: 300000, flatten: false, makeEmptyDirs: false, noDefaultExcludes: false, patternSeparator: '[, ]+', remoteDirectory: '', remoteDirectorySDF: false, removePrefix: '', sourceFiles: '')], usePromotionTimestamp: false, useWorkspaceInPromotion: false, verbose: true)])
			}
		}

		stage('Deploy') {
			steps {
				sshPublisher(publishers: [sshPublisherDesc(configName: 'General-Server', transfers: [sshTransfer(cleanRemote: false, excludes: '',
					execCommand: """
						cd ${APP_DIR}
						rm -rf frontend/web/assets/* backend/web/assets/* frontend/runtime/cache/* backend/runtime/cache/* console/runtime/cache/*
						chmod -R 777 frontend/runtime backend/runtime console/runtime frontend/web/assets backend/web/assets backend/web/uploads
						if [ -n "${PHP_FPM}" ]; then sudo systemctl reload ${PHP_FPM}; fi
					""",
					execTimeout: 120000, flatten: false, makeEmptyDirs: false, noDefaultExcludes: false, patternSeparator: '[, ]+', remoteDirectory: '', remoteDirectorySDF: false, removePrefix: '', sourceFiles: '')], usePromotionTimestamp: false, useWorkspaceInPromotion: false, verbose: true)])
			}
		}
	}

	post {
		always {
			emailext body: 'Check console output at $BUILD_URL/console to view the results.', subject: '$PROJECT_NAME - Build # $BUILD_NUMBER - $BUILD_STATUS!', to: 'akash.sharma@matellio.com'
		}
	}
}
