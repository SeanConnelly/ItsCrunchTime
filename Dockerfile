# The online demo of Crunch Time SCO, on InterSystems Developer Cloud: one container.
# (To run Crunch Time SCO yourself, use ./install.sh, which uses docker-compose.yml.)
#
# SCO Community Edition with the classes of src/ compiled, and the sign-in form filled in with the demo account.
# The install (data, cubes, production, KPIs, the issues SCO raises) is done while the image is built. At every start
# of the container the IRIS init method sets the admin password, the demo account, the reset and the weather service:
#
#   SC:##class(CrunchCoDemo.Init).Run()
#
# with the variable CRUNCH_ADMIN_PASSWORD, the password of the administrator accounts (default SYS, for a local test).
FROM containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3

USER root
# CrunchCo.Package keeps the contest dataset in /external/dataset
RUN mkdir -p /external && chown 51773:51773 /external
USER irisowner

# the address of the demo on its own opens the screens
RUN printf 'RedirectMatch ^/$ /crunchco/index.html\nRedirectMatch ^/crunchco/?$ /crunchco/index.html\n' >> /usr/irissys/httpd/conf/httpd-local.conf

COPY --chown=irisowner:irisowner src /opt/hr/src
# visitors sign in with the demo account, not the administrator
RUN sed -i 's/value="superuser"/value="sam"/; s/value="SYS"/value="sam"/' /opt/hr/src/web/js/common.js \
 && grep -q 'value="sam" autocomplete="current-password"' /opt/hr/src/web/js/common.js \
 && iris start IRIS quietly \
 && iris session IRIS -U SC < /opt/hr/src/installer/demo-build.script \
 && iris stop IRIS quietly
