# The online demo of Crunch Time SCO, on InterSystems Developer Cloud: one container.
# (To run Crunch Time SCO yourself, use ./install.sh, which uses docker-compose.yml.)
#
# SCO Community Edition with the classes of src/ compiled, and the sign-in form filled in with the demo account.
# The install runs at every start of the container: the IRIS init method sets the admin password and starts it as a
# background job (Developer Cloud runs the init method as a start hook, which must end quickly):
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
# Developer Cloud gives the container 1, 2 or 4 GB. Sized from the host's memory, IRIS's caches outgrow that and the
# container is stopped: fix them, small.
RUN printf '[config]\nglobals=0,0,256,0,0,0\nroutines=64\n' > /tmp/memory.cpf
# visitors sign in with the demo account, not the administrator
RUN sed -i 's/value="superuser"/value="sam"/; s/value="SYS"/value="sam"/' /opt/hr/src/web/js/common.js \
 && grep -q 'value="sam" autocomplete="current-password"' /opt/hr/src/web/js/common.js \
 && iris start IRIS quietly \
 && iris merge IRIS /tmp/memory.cpf \
 && iris session IRIS -U SC < /opt/hr/src/installer/demo-build.script \
 && iris stop IRIS quietly
