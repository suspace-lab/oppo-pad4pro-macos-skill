#!/usr/bin/env python3
"""LAN HTTP proxy for the tablet: GitHub via local Clash, everything else direct."""
import asyncio
import json
import re
import socket
import sys
import urllib.parse
import urllib.request

LISTEN_HOST = "0.0.0.0"
LISTEN_PORT = 18888
UPSTREAM_HOST = "127.0.0.1"
UPSTREAM_PORT = 7897
BUFFER_SIZE = 4 << 20
IFACE = "en0"
REAL_IPS = {}


def via_clash(host: str) -> bool:
    host = host.lower().rstrip(".")
    return (
        host == "github.com"
        or host.endswith(".github.com")
        or host.endswith(".githubusercontent.com")
        or host.endswith(".githubassets.com")
    )


async def pipe(reader, writer):
    try:
        while True:
            data = await reader.read(262144)
            if not data:
                break
            writer.write(data)
            await writer.drain()
    except (ConnectionError, asyncio.CancelledError):
        pass
    finally:
        try:
            writer.close()
        except Exception:
            pass


def tune(writer):
    sock = writer.get_extra_info("socket")
    if sock is None:
        return
    try:
        sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, BUFFER_SIZE)
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_SNDBUF, BUFFER_SIZE)
    except OSError as exc:
        print(f"socket tune failed: {exc!r}", flush=True)


def doh_a(host):
    """Resolve a real IPv4 address with AliDNS DoH; system DNS is Clash fake-IP here."""
    url = "https://dns.alidns.com/resolve?name=" + urllib.parse.quote(host) + "&type=A"
    proxy = f"http://{UPSTREAM_HOST}:{UPSTREAM_PORT}"
    opener = urllib.request.build_opener(
        urllib.request.ProxyHandler({"http": proxy, "https": proxy})
    )
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with opener.open(request, timeout=8) as response:
        data = json.loads(response.read())
    return [a["data"] for a in data.get("Answer", []) if a.get("type") == 1]


async def resolve_real(host):
    if host in REAL_IPS:
        return REAL_IPS[host]
    try:
        ips = await asyncio.to_thread(doh_a, host)
    except Exception as exc:
        print(f"DoH {host} failed: {exc!r}", flush=True)
        ips = []
    REAL_IPS[host] = ips[0] if ips else None
    return REAL_IPS[host]


async def open_direct(host, port):
    """Connect through the physical NIC to a real IP, bypassing the Clash TUN."""
    ip = await resolve_real(host)
    if ip:
        loop = asyncio.get_running_loop()
        sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        sock.setblocking(False)
        try:
            sock.setsockopt(
                socket.IPPROTO_IP,
                getattr(socket, "IP_BOUND_IF", 25),
                socket.if_nametoindex(IFACE),
            )
            await loop.sock_connect(sock, (ip, port))
            print(f"direct {host} -> {ip}:{port} via {IFACE}", flush=True)
            return await asyncio.open_connection(sock=sock)
        except Exception as exc:
            print(f"direct {host} -> {ip}:{port} failed: {exc!r}", flush=True)
            sock.close()
    return await asyncio.open_connection(host, port)


async def handle(client_reader, client_writer):
    try:
        header = await asyncio.wait_for(
            client_reader.readuntil(b"\r\n\r\n"), timeout=15
        )
    except Exception as exc:
        print(f"client header failed: {exc!r}", flush=True)
        client_writer.close()
        return
    first = header.split(b"\r\n", 1)[0].decode("latin1", "replace")
    try:
        method, target, version = first.split(" ", 2)
    except ValueError:
        client_writer.close()
        return
    if method.upper() == "CONNECT":
        host, _, port_s = target.rpartition(":")
        host = host.strip("[]")
        port = int(port_s or "443")
        tune(client_writer)
        try:
            if via_clash(host):
                upstream_reader, upstream_writer = await asyncio.open_connection(
                    UPSTREAM_HOST, UPSTREAM_PORT
                )
                tune(upstream_writer)
                upstream_writer.write(header)
                await upstream_writer.drain()
                print(f"CONNECT {host}:{port} via clash", flush=True)
            else:
                upstream_reader, upstream_writer = await open_direct(host, port)
                tune(upstream_writer)
                client_writer.write(b"HTTP/1.1 200 Connection Established\r\n\r\n")
                await client_writer.drain()
                print(f"CONNECT {host}:{port} via direct", flush=True)
        except Exception as exc:
            print(f"CONNECT {host}:{port} upstream failed: {exc!r}", flush=True)
            client_writer.close()
            return
        await asyncio.gather(
            pipe(client_reader, upstream_writer),
            pipe(upstream_reader, client_writer),
            return_exceptions=True,
        )
        return

    # Plain HTTP is not used by the installer for these downloads, but relay it safely.
    m = re.search(br"(?im)^Host:\s*([^\r\n:]+)", header)
    host = m.group(1).decode("latin1", "replace").strip() if m else ""
    try:
        if via_clash(host):
            upstream_reader, upstream_writer = await asyncio.open_connection(
                UPSTREAM_HOST, UPSTREAM_PORT
            )
            print(f"HTTP {host} via clash", flush=True)
        else:
            port = 80
            destination = target
            m2 = re.match(r"http://([^/]+)(/.*)?$", target, re.I)
            if m2:
                hostport = m2.group(1)
                path = m2.group(2) or "/"
                if ":" in hostport:
                    host, _, ps = hostport.rpartition(":")
                    port = int(ps)
                else:
                    host = hostport
                first2 = first.replace(target, path, 1)
                header = header.replace(first.encode("latin1"), first2.encode("latin1"), 1)
            upstream_reader, upstream_writer = await open_direct(host, port)
            print(f"HTTP {host} via direct", flush=True)
        upstream_writer.write(header)
        await upstream_writer.drain()
    except Exception as exc:
        print(f"HTTP upstream failed: {exc!r}", flush=True)
        client_writer.close()
        return
    await asyncio.gather(
        pipe(client_reader, upstream_writer),
        pipe(upstream_reader, client_writer),
        return_exceptions=True,
    )


async def main():
    server = await asyncio.start_server(handle, LISTEN_HOST, LISTEN_PORT)
    print(
        f"selective proxy listening on {LISTEN_HOST}:{LISTEN_PORT}; GitHub -> "
        f"{UPSTREAM_HOST}:{UPSTREAM_PORT}, others direct",
        flush=True,
    )
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        sys.exit(0)
