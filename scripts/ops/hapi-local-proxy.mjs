#!/usr/bin/env node

import http from 'node:http';
import https from 'node:https';
import { URL } from 'node:url';

const upstream = new URL(process.env.HAPI_PROXY_UPSTREAM_URL || 'https://8.155.0.58.sslip.io');
const listenHost = process.env.HAPI_PROXY_LISTEN_HOST || '127.0.0.1';
const listenPort = Number.parseInt(process.env.HAPI_PROXY_LISTEN_PORT || '13006', 10);

if (!Number.isFinite(listenPort) || listenPort <= 0) {
    console.error(`[local-proxy] invalid listen port: ${process.env.HAPI_PROXY_LISTEN_PORT ?? ''}`);
    process.exit(1);
}

const upstreamRequest = upstream.protocol === 'https:' ? https.request : http.request;
const defaultPort = upstream.protocol === 'https:' ? 443 : 80;

function buildRequestOptions(req) {
    const headers = { ...req.headers };
    headers.host = upstream.host;

    return {
        protocol: upstream.protocol,
        hostname: upstream.hostname,
        port: upstream.port ? Number.parseInt(upstream.port, 10) : defaultPort,
        method: req.method,
        path: req.url,
        headers,
    };
}

function writeUpgradeResponse(socket, response) {
    const statusLine = `HTTP/1.1 ${response.statusCode} ${response.statusMessage}\r\n`;
    const headers = Object.entries(response.headers)
        .flatMap(([key, value]) => {
            if (value == null) return [];
            if (Array.isArray(value)) {
                return value.map((item) => `${key}: ${item}\r\n`);
            }
            return `${key}: ${value}\r\n`;
        })
        .join('');

    socket.write(`${statusLine}${headers}\r\n`);
}

const server = http.createServer((req, res) => {
    const proxyReq = upstreamRequest(buildRequestOptions(req), (proxyRes) => {
        res.writeHead(proxyRes.statusCode || 502, proxyRes.statusMessage, proxyRes.headers);
        proxyRes.pipe(res);
    });

    proxyReq.on('error', (error) => {
        if (!res.headersSent) {
            res.writeHead(502, { 'content-type': 'text/plain; charset=utf-8' });
        }
        res.end(`upstream proxy error: ${error.message}\n`);
    });

    req.pipe(proxyReq);
});

server.on('upgrade', (req, socket, head) => {
    const proxyReq = upstreamRequest(buildRequestOptions(req));

    proxyReq.on('upgrade', (proxyRes, proxySocket, proxyHead) => {
        writeUpgradeResponse(socket, proxyRes);

        if (head.length > 0) {
            proxySocket.write(head);
        }
        if (proxyHead.length > 0) {
            socket.write(proxyHead);
        }

        proxySocket.pipe(socket);
        socket.pipe(proxySocket);

        proxySocket.on('error', () => socket.destroy());
        socket.on('error', () => proxySocket.destroy());
    });

    proxyReq.on('response', (proxyRes) => {
        writeUpgradeResponse(socket, proxyRes);
        proxyRes.pipe(socket);
    });

    proxyReq.on('error', (error) => {
        socket.write(
            `HTTP/1.1 502 Bad Gateway\r\ncontent-type: text/plain; charset=utf-8\r\nconnection: close\r\n\r\nupstream proxy error: ${error.message}\n`
        );
        socket.destroy();
    });

    proxyReq.end();
});

server.listen(listenPort, listenHost, () => {
    console.log(`[local-proxy] listening on http://${listenHost}:${listenPort}`);
    console.log(`[local-proxy] upstream ${upstream.origin}`);
});

function shutdown(signal) {
    console.log(`[local-proxy] shutting down (${signal})`);
    server.close(() => process.exit(0));
}

process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));
