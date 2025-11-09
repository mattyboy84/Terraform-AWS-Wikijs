FROM requarks/wiki:2.5

USER root

RUN apk add --no-cache python3 py3-virtualenv
RUN apk add --no-cache jq

RUN python3 -m venv /opt/awscli \
    && /opt/awscli/bin/pip install --upgrade pip \
    && /opt/awscli/bin/pip install awscli

RUN ln -s /opt/awscli/bin/aws /usr/local/bin/aws

USER node

COPY entrypoint.sh /entrypoint.sh

EXPOSE 3000

ENTRYPOINT ["/entrypoint.sh"]
