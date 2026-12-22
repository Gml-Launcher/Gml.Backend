FROM docker.angie.software/angie:1.12.7-templated

LABEL org.opencontainers.image.source="https://github.com/Gml-Launcher/Gml.Backend"

ENV GML_PROXY_MODE=external \
    GML_PROXY_DOMAIN= \
    GML_PROXY_ADDRESS_TYPE=domain

COPY angie.conf /etc/angie/templates/angie.conf
COPY gml-routes.conf /etc/angie/gml-routes.conf

EXPOSE 80 443
