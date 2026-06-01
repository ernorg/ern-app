FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    curl ca-certificates git nginx \
  && rm -rf /var/lib/apt/lists/*

RUN curl -L https://foundry.paradigm.xyz | bash
ENV PATH="/root/.foundry/bin:${PATH}"
RUN foundryup

COPY apps/platform/contracts/v2 /contracts/v2
COPY apps/platform/contracts/v1/src /contracts/v1/src
RUN cd /contracts/v2 && forge soldeer install && forge build

COPY apps/anvil-testnet/nginx.conf /etc/nginx/nginx.conf
COPY apps/anvil-testnet/start.sh /start.sh
RUN chmod +x /start.sh

CMD ["/start.sh"]
