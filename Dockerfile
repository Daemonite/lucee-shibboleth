# Source of the latest Tomcat and Java patch releases, which are newer than the
# ones frozen into the Lucee base image. Keep it on the same Tomcat/Java/OS line
# as the base image (see its -tomcat11.0-jre21-temurin-noble tag). To pin:
#   --build-arg TOMCAT_IMAGE=tomcat:11.0.30-jre21-temurin-noble
# Build with "docker build --pull --no-cache" so that this tag and the OS
# packages (including Apache and Shibboleth) are refreshed, not taken from cache.
ARG TOMCAT_IMAGE=tomcat:11.0-jre21-temurin-noble

FROM ${TOMCAT_IMAGE} AS tomcat

FROM lucee/lucee:6.2.8.20

# Upgrade Java and Tomcat in place. Lucee's conf/, lucee/, bin/setenv.sh,
# bin/prewarm.sh and lib/javax.*.jar are left as they are; the jars Tomcat
# ships with a version in the file name are removed first so no stale copy stays.
RUN rm -rf /opt/java/openjdk \
		/usr/local/tomcat/lib/ecj-*.jar \
		/usr/local/tomcat/lib/jakartaee-migration-*.jar \
		/usr/local/tomcat/native-jni-lib \
		/usr/local/tomcat/webapps.dist
COPY --from=tomcat /opt/java/openjdk/ /opt/java/openjdk/
COPY --from=tomcat /usr/local/tomcat/bin/ /usr/local/tomcat/bin/
COPY --from=tomcat /usr/local/tomcat/lib/ /usr/local/tomcat/lib/
COPY --from=tomcat /usr/local/tomcat/native-jni-lib/ /usr/local/tomcat/native-jni-lib/
COPY --from=tomcat /usr/local/tomcat/webapps.dist/ /usr/local/tomcat/webapps.dist/
COPY --from=tomcat /usr/local/tomcat/RELEASE-NOTES /usr/local/tomcat/RUNNING.txt /usr/local/tomcat/
# Show the resulting versions in the build log; fails the build if either is broken
RUN java -version && version.sh

RUN apt-get update && \
    apt-get upgrade -y && \
	apt-get install -y \
		supervisor \
		apache2 \
		libapache2-mod-shib \
	&& \
	apt-get clean && \
	rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

COPY config/apache2/ /etc/apache2/
COPY config/shibboleth3/ /etc/shibboleth/
COPY config/supervisor/ /etc/supervisor/conf.d/
COPY shibd-foreground.sh /usr/bin/shibd-foreground.sh
RUN chmod +x /usr/bin/shibd-foreground.sh

ONBUILD RUN rm -rf /var/www/*

EXPOSE 80 443

CMD ["supervisord", "-c", "/etc/supervisor/supervisord.conf"]
