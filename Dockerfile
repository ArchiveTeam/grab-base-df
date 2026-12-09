ARG TLSTYPE=openssl
FROM atdr.meo.ws/archiveteam/wget-lua:v1.21.3-at-${TLSTYPE} AS wget
FROM python:3.9-slim-bookworm AS base
COPY --from=wget /wget /usr/local/bin/wget-lua
COPY --from=wget /usr/local/lib /usr/local/lib
COPY --from=wget /etc/ssl/certs /etc/ssl/certs
COPY --from=wget /usr/local/etc/wgetrc /usr/local/etc/wgetrc
RUN ldconfig
ENV LC_ALL=C
RUN DEBIAN_FRONTEND=noninteractive DEBIAN_PRIORITY=critical apt-get -qqy --no-install-recommends -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold -o Dpkg::Options::=--force-unsafe-io update \
 && DEBIAN_FRONTEND=noninteractive DEBIAN_PRIORITY=critical apt-get -qqy --no-install-recommends -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold -o Dpkg::Options::=--force-unsafe-io upgrade \
 && DEBIAN_FRONTEND=noninteractive DEBIAN_PRIORITY=critical apt-get -qqy --no-install-recommends -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold -o Dpkg::Options::=--force-unsafe-io install \
  gzip sudo rsync gcc git luarocks bash tini \
  # for PDF to HTML conversion
  poppler-utils \
  # for lua 'idn2'
  libidn2-dev \
  # for lua 'luasec'
  libssl-dev \
  # for lua 'luazip'
  libzzip-dev \
  libpsl5 \
  # for lua 'lua-zlib'
  zlib1g-dev \
  # for lua 'org.conman.dns'
  make \
 && rm -rf /var/lib/apt/lists/*
RUN chmod +x /usr/local/bin/wget-lua
RUN /usr/local/bin/wget-lua --help | grep -iE "gnu|warc|lua|dns|host|resolv"

FROM base AS pledge_build
RUN cd /tmp \
 && wget-lua https://github.com/jart/pledge/archive/8693ebe15a30bd4235165ad72a469da29ca067cf.tar.gz -O pledge.tar.gz \
 && echo 'ec34a84ce45ece399048a0a1458c5bcc4936676f038fcf96eb4d8e324439897c  pledge.tar.gz' | sha256sum --check \
 && tar xf pledge.tar.gz \
 && cd pledge-8693ebe15a30bd4235165ad72a469da29ca067cf \
 && make LDFLAGS='-z noexecstack' \
 && mkdir /pledge \
 && cp o/pledge /pledge/

FROM base
LABEL version="20261209.02"
COPY rocks/requirements-0-0.rockspec /tmp/rocks/requirements-0-0.rockspec
COPY rocks/miniblooms-0.5-2.rockspec /tmp/rocks/miniblooms-0.5-2.rockspec
COPY rocks/luasocket-3.1.0-2-patches.lua /tmp/rocks/luasocket-3.1.0-2-patches.lua
COPY requirements.txt /tmp/requirements.txt
WORKDIR /tmp
RUN luarocks install rocks/miniblooms-0.5-2.rockspec
RUN luarocks download --rockspec luasocket 3.1.0-1 \
 && cat luasocket-3.1.0-1.rockspec rocks/luasocket-3.1.0-2-patches.lua > luasocket-3.1.0-2.rockspec \
 && luarocks install luasocket-3.1.0-2.rockspec
RUN luarocks install --only-deps rocks/requirements-0-0.rockspec
RUN pip install --no-cache-dir -r requirements.txt
COPY --from=pledge_build /pledge/pledge /usr/local/bin/pledge
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
WORKDIR /grab
ONBUILD COPY . /grab
ONBUILD RUN (test -x warrior-install.sh || touch warrior-install.sh) && sh warrior-install.sh
ONBUILD RUN ln -fs /usr/local/bin/wget-lua /grab/wget-at
STOPSIGNAL SIGINT
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
