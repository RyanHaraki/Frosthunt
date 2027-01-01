import { DurableObject } from "cloudflare:workers";

const path = /^\/v1\/(host|join)\/([ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{6})$/;
const MiB = 1024 * 1024;

export default {
  async fetch(request, env) {
    const match = path.exec(new URL(request.url).pathname);
    if (!match) return new Response(null, { status: 404 });
    if (request.method !== "GET" || request.headers.get("Upgrade")?.toLowerCase() !== "websocket") {
      return new Response(null, { status: 426 });
    }
    const key = request.headers.get("CF-Connecting-IP") || "local";
    const { success } = await env.ATTEMPTS.limit({ key });
    if (!success) return reject("slow");
    return env.ROOMS.getByName(match[2]).fetch(request);
  }
};

function upgrade(socket) {
  return new Response(null, { status: 101, webSocket: socket });
}

function reject(reason) {
  const [client, server] = Object.values(new WebSocketPair());
  server.accept();
  server.send("error " + reason);
  server.close(4000, reason);
  return upgrade(client);
}

// Bound bursts per sender, including the initial survey and mid-hunt replay.
function budget() {
  return { time: Date.now(), frames: 600, bytes: 4 * MiB };
}

function consume(bucket, size) {
  const now = Date.now();
  const dt = Math.max(0, now - bucket.time) / 1000;
  bucket.time = now;
  bucket.frames = Math.min(600, bucket.frames + 300 * dt) - 1;
  bucket.bytes = Math.min(4 * MiB, bucket.bytes + MiB * dt) - size;
  return bucket.frames >= 0 && bucket.bytes >= 0;
}

export class Hunt extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.peers = new Map();
    this.traffic = new WeakMap();
    // Restore live sockets after hibernation. No room database is needed.
    for (const socket of ctx.getWebSockets()) {
      if (socket.readyState !== WebSocket.OPEN) continue;
      const { id } = socket.deserializeAttachment();
      this.peers.set(id, socket);
      this.traffic.set(socket, budget());
    }
  }

  fetch(request) {
    const hosting = new URL(request.url).pathname.startsWith("/v1/host/");
    const host = this.peers.get(1);
    if (hosting && host) return reject("taken");
    if (!hosting && !host) return reject("missing");
    if (this.peers.size >= 4) return reject("full");

    const [client, socket] = Object.values(new WebSocketPair());
    // Never recycle an ID during the hunt. In-flight state can refer to old guests.
    const id = hosting ? 1 : host.deserializeAttachment().next;
    this.ctx.acceptWebSocket(socket);
    this.peers.set(id, socket);
    this.traffic.set(socket, budget());
    socket.serializeAttachment({ id, next: 2 });
    if (!hosting) {
      host.serializeAttachment({ id: 1, next: id + 1 });
      host.send("add " + id);
    }
    socket.send("ready " + id);
    return upgrade(client);
  }

  webSocketMessage(socket, frame) {
    const { id } = socket.deserializeAttachment();
    if (this.peers.get(id) !== socket) return;
    if (id === 1 && typeof frame === "string" && /^kick [0-9]{1,10}$/.test(frame) &&
        consume(this.traffic.get(socket), frame.length)) {
      const guest = this.peers.get(Number(frame.slice(5)));
      if (guest && guest !== socket) this.drop(guest, 4004, "removed");
      return;
    }
    if (!(frame instanceof ArrayBuffer) || frame.byteLength <= 4 || frame.byteLength > MiB ||
        !consume(this.traffic.get(socket), frame.byteLength)) {
      this.drop(socket, 4001, "invalid frame or rate");
      return;
    }
    const header = new DataView(frame);
    const target = header.getInt32(0, true);
    header.setInt32(0, id, true);
    for (const [peer, destination] of this.peers) {
      // Guests never see each other's packets, even for broadcast RPCs.
      if (peer === id || (id !== 1 && peer !== 1)) continue;
      if (target > 0 ? target !== peer : -target === peer) continue;
      destination.send(frame);
    }
  }

  drop(socket, code, reason) {
    const { id } = socket.deserializeAttachment();
    if (this.peers.get(id) !== socket) return;
    this.peers.delete(id);
    if (code === 4004) socket.send("error removed");
    socket.close(code, reason);
    if (id === 1) {
      for (const guest of this.peers.values()) {
        guest.send("error ended");
        guest.close(4002, "host left");
      }
      this.peers.clear();
    } else {
      this.peers.get(1)?.send("remove " + id);
    }
  }

  webSocketClose(socket) {
    this.drop(socket, 1000, "left");
  }

  webSocketError(socket) {
    this.drop(socket, 4003, "socket error");
  }
}
