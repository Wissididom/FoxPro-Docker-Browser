# syntax=docker/dockerfile:1

# --- Visual FoxPro runtime installers (pinned, checksum-verified) ------------
FROM scratch AS runtimes
ARG BASE=https://raw.githubusercontent.com/VFPX/VFPRuntimeInstallers/cdfc7f86524802dc2c8dd0366565f91cae7de505
ADD --chmod=644 --checksum=sha256:592e46e216bee6334eeb8baff50203e43d5b822a1f852146fe3f2b7bf4a18bf8 ${BASE}/VFP5SP1RT.EXE /
ADD --chmod=644 --checksum=sha256:a57696c91df3a600d1eb5780e500ce36b3b39264ed7658c41544fc3ae218284b ${BASE}/VFP5SP1RT.W02 /
ADD --chmod=644 --checksum=sha256:cda67ba93e1d3c9ede5b83433ae9aaa81057c9fe51ef1f9d47d943c085752084 ${BASE}/VFP5SP1RT.W03 /
ADD --chmod=644 --checksum=sha256:a93d5deca695c9c67d35ea42d33a017bed0e385f399172ccd0b40553aa90895d ${BASE}/VFP6SP5RT.EXE /
ADD --chmod=644 --checksum=sha256:0066ea90a46673e15c0f9228467a0ac25aa6a87af9d32249e308882b7f8b5e7b ${BASE}/VFP7SP1RT.exe /
ADD --chmod=644 --checksum=sha256:3369963d68a3e00220b9f8c9c2c29ca321095f1b7e95af858c53f7059f26bced ${BASE}/VFP8SP1RT.exe /
ADD --chmod=644 --checksum=sha256:27db071d581561ab431b08e8c7fe5b2daf4ac86fda25679976340009e9a3613e ${BASE}/VFP9SP2RT.exe /

# --- Final image -------------------------------------------------------------
FROM debian:trixie-slim

RUN dpkg --add-architecture i386 \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      wine wine32:i386 dosbox-x \
      tigervnc-standalone-server tigervnc-tools novnc websockify openbox \
      cups-daemon cups-client printer-driver-cups-pdf libcups2t64:i386 \
      python3-tk fonts-liberation fonts-wine locales \
      ca-certificates curl tini procps x11-utils \
 && rm -rf /var/lib/apt/lists/*

# WINEDLLOVERRIDES suppresses Wine's "install Mono/Gecko" prompts.
ENV WINEARCH=win32 \
    WINEPREFIX=/wine \
    WINEDEBUG=-all \
    WINEDLLOVERRIDES=mscoree,mshtml= \
    LANG=C.UTF-8

RUN useradd -m -u 1000 fox && install -d -o fox -g fox /wine /app /drives /prints

COPY install-runtimes.sh /usr/local/lib/foxpro/
RUN --mount=from=runtimes,target=/runtimes \
    setpriv --reuid=fox --regid=fox --clear-groups env HOME=/home/fox \
      bash /usr/local/lib/foxpro/install-runtimes.sh /runtimes

COPY rootfs/ /
# Printer description for the PDF printer, and fonts for DOSBox-X's printer.
RUN mkdir -p /etc/foxpro/cups/ppd \
 && cp /usr/share/ppd/cups-pdf/CUPS-PDF_opt.ppd /etc/foxpro/cups/ppd/PDF.ppd \
 && mkdir /etc/foxpro/printer-fonts && cd /etc/foxpro/printer-fonts \
 && f=/usr/share/fonts/truetype/liberation \
 && ln -s $f/LiberationMono-Regular.ttf courier.ttf \
 && ln -s $f/LiberationMono-Regular.ttf ocra.ttf \
 && ln -s $f/LiberationSerif-Regular.ttf roman.ttf \
 && ln -s $f/LiberationSerif-Italic.ttf script.ttf \
 && ln -s $f/LiberationSans-Regular.ttf sansserif.ttf \
 && for x in *.ttf; do test -e "$x" || exit 1; done

WORKDIR /app
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s \
  CMD curl -fsS -o /dev/null http://127.0.0.1:8080/ && pgrep -x Xvnc >/dev/null
ENTRYPOINT ["tini", "--", "/usr/local/bin/foxpro-entrypoint"]
