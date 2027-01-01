#syntax=docker/dockerfile:1.29-labs
FROM eclipse-temurin:21 AS build

WORKDIR /app
COPY --exclude=entrypoint.sh . .
RUN ./gradlew --no-daemon --info war -x test -x integrationTest

FROM jetty:12.0.42-jre21 AS production

LABEL \
  description="Deploy Jenkins infra account app" \
  project="https://github.com/jenkins-infra/account-app" \
  maintainer="infra@lists.jenkins-ci.org"

ENV CIRCUIT_BREAKER_FILE=/etc/accountapp/circuitBreaker.txt
ENV SMTP_SERVER=localhost
ENV SMTP_SENDER=admin@jenkins-ci.org
ENV APP_URL=http://accounts.jenkins.io/

EXPOSE 8080

# hadolint ignore=DL3066
USER root

# /home/jetty/.app is apparently needed by Stapler for some weird reason. O_O
RUN \
  mkdir -p /home/jetty/.app &&\
  mkdir -p /etc/accountapp

COPY --chown=jetty:root --from=build /app/build/libs/accountapp*.war /var/lib/jetty/webapps/ROOT.war

COPY entrypoint.sh /entrypoint.sh

RUN chmod 0755 /entrypoint.sh &&\
  chown -R jetty:root /etc/accountapp &&\
  chown -R jetty:root /var/lib/jetty &&\
  java -jar "${JETTY_HOME}/start.jar" --add-modules=ee10-deploy

COPY circuitBreaker.txt /etc/accountapp/circuitBreaker.txt

# hadolint ignore=DL3066
USER jetty

ENTRYPOINT ["bash","/entrypoint.sh"]
