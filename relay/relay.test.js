import assert from "node:assert/strict";
import { on, once } from "node:events";
import { after, before, test } from "node:test";
import { unstable_dev } from "wrangler";
import WebSocket from "ws";

let worker;
before(async () => {
  worker = await unstable_dev("relay.js", {
    local: true, persist: false, port: 18790, logLevel: "error",
    experimental: { disableExperimentalWarning: true, disableDevRegistry: true }
  });
});
after(() => worker?.stop());

function frame(id, text = "hunt") {
  const data = Buffer.alloc(4 + text.length);
  data.writeInt32LE(id);
  data.write(text, 4);
  return data;
}

function connect(t, path) {
  const socket = new WebSocket("ws://127.0.0.1:" + worker.port + "/v1/" + path);
  const messages = on(socket, "message");
  const closed = once(socket, "close");
  t.after(() => socket.terminate());
  return {
    socket, closed,
    async expect(expected) {
      const { value: [data, binary] } = await messages.next();
      assert.deepEqual(binary ? data : data.toString(), expected);
    }
  };
}

test("room ownership, host-only routing, departure, and code reuse", { timeout: 28000 }, async t => {
  assert.equal((await worker.fetch("/v1/host/ABC!23")).status, 404);
  assert.equal((await worker.fetch("/v1/host/ABC123")).status, 404);
  assert.equal((await worker.fetch("/v1/host/RAPTR2")).status, 426);
  const host = connect(t, "host/RAPTR2");
  await host.expect("ready 1");
  const pong = once(host.socket, "pong");
  host.socket.ping("probe");
  assert.equal((await pong)[0].toString(), "probe");
  await connect(t, "join/RAPTR3").expect("error missing");
  await connect(t, "host/RAPTR2").expect("error taken");
  const a = connect(t, "join/RAPTR2");
  await host.expect("add 2");
  await a.expect("ready 2");
  const b = connect(t, "join/RAPTR2");
  await host.expect("add 3");
  await b.expect("ready 3");
  const c = connect(t, "join/RAPTR2");
  await host.expect("add 4");
  await c.expect("ready 4");
  await connect(t, "join/RAPTR2").expect("error full");

  a.socket.send(frame(3, "forbidden"));
  a.socket.send(frame(0, "to host"));
  await host.expect(frame(2, "to host"));
  host.socket.send(frame(2, "one"));
  host.socket.send(frame(-3, "exclude"));
  host.socket.send(frame(0));
  await a.expect(frame(1, "one"));
  await a.expect(frame(1, "exclude"));
  await a.expect(frame(1));
  await b.expect(frame(1));
  await c.expect(frame(1, "exclude"));
  await c.expect(frame(1));

  a.socket.send("kick 3");
  await host.expect("remove 2");
  assert.equal((await a.closed)[0], 4001);
  const d = connect(t, "join/RAPTR2");
  await d.expect("ready 5");
  await host.expect("add 5");
  host.socket.send("kick 3");
  await host.expect("remove 3");
  await b.expect("error removed");
  b.socket.close();
  assert.equal((await b.closed)[0], 4004);
  c.socket.close();
  await host.expect("remove 4");
  host.socket.close();
  await d.expect("error ended");
  d.socket.close();
  assert.equal((await d.closed)[0], 4002);
  await connect(t, "join/RAPTR2").expect("error missing");
  await connect(t, "host/RAPTR2").expect("ready 1");
});

test("reject truncated and oversized packets", { timeout: 5000 }, async t => {
  const host = connect(t, "host/LAKE22");
  await host.expect("ready 1");
  for (const [id, size] of [[2, 4], [3, 1048577]]) {
    const guest = connect(t, "join/LAKE22");
    await guest.expect("ready " + id);
    await host.expect("add " + id);
    guest.socket.send(Buffer.alloc(size));
    await host.expect("remove " + id);
    assert.equal((await guest.closed)[0], 4001);
  }
});
