// APNs, shared by the notify function. Spoken directly, no Firebase: a provider
// token (ES256, signed with the .p8 key) goes in the authorization header over
// HTTP/2. TestFlight and App Store builds use the production host, a build run
// from Xcode uses the sandbox one, and a token only works on its own, so a
// refused token is tried on the other before being given up on. A token APNs
// says is dead is reported as such, and the caller deletes it.
//
// Secrets, set with `supabase secrets set`: APNS_KEY_P8, APNS_KEY_ID,
// APNS_TEAM_ID, APNS_BUNDLE_ID.

const b64url = (data: ArrayBuffer | string) => {
  const bytes = typeof data === "string"
    ? new TextEncoder().encode(data)
    : new Uint8Array(data);
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

// A provider token is good for an hour at most and APNs refuses one that is
// regenerated more than every 20 minutes, so it is cached for 40.
let cached: { jwt: string; at: number } | null = null;

async function providerToken(): Promise<string> {
  if (cached && Date.now() - cached.at < 40 * 60 * 1000) return cached.jwt;
  const pem = Deno.env.get("APNS_KEY_P8")!;
  const der = Uint8Array.from(
    atob(pem.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "")),
    (c) => c.charCodeAt(0),
  );
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"],
  );
  const header = b64url(
    JSON.stringify({ alg: "ES256", kid: Deno.env.get("APNS_KEY_ID") }),
  );
  const claims = b64url(
    JSON.stringify({
      iss: Deno.env.get("APNS_TEAM_ID"),
      iat: Math.floor(Date.now() / 1000),
    }),
  );
  const signature = await crypto.subtle.sign(
    { name: "ECDSA", hash: "SHA-256" },
    key,
    new TextEncoder().encode(`${header}.${claims}`),
  );
  const jwt = `${header}.${claims}.${b64url(signature)}`;
  cached = { jwt, at: Date.now() };
  return jwt;
}

// What APNs last answered, for a caller that wants to say why a push did not
// go (host, status, reason). Read right after a send.
export let lastRefusal = "";

export type Outcome = "sent" | "dead" | "retry-other-host" | "wrong-env" | "failed";

async function sendOnce(
  host: string,
  token: string,
  payload: unknown,
): Promise<Outcome> {
  const res = await fetch(`https://${host}/3/device/${token}`, {
    method: "POST",
    headers: {
      authorization: `bearer ${await providerToken()}`,
      "apns-topic": Deno.env.get("APNS_BUNDLE_ID")!,
      "apns-push-type": "alert",
      "apns-priority": "10",
      "content-type": "application/json",
    },
    body: JSON.stringify(payload),
  });
  if (res.status === 200) return "sent";
  let reason = "";
  try {
    reason = (await res.json()).reason ?? "";
  } catch (_) { /* no body */ }
  lastRefusal += `${lastRefusal ? " | " : ""}${host} ${res.status} ${reason}`;
  // BadDeviceToken is what the wrong host answers for a token that is fine on
  // the other one, so it is not proof of death on its own.
  // BadEnvironmentKeyInToken is the same story from the other side: the token
  // belongs to the other environment, or the key is not enabled for this one.
  // The answer of the second host tells which, and both are kept in lastRefusal.
  if (reason === "BadDeviceToken") return "retry-other-host";
  if (reason === "BadEnvironmentKeyInToken") return "wrong-env";
  if (res.status === 410 || reason === "Unregistered") return "dead";
  console.error("apns refused", res.status, reason);
  return "failed";
}

export async function send(token: string, payload: unknown): Promise<Outcome> {
  lastRefusal = "";
  const first = await sendOnce("api.push.apple.com", token, payload);
  if (first !== "retry-other-host" && first !== "wrong-env") return first;
  const second = await sendOnce("api.sandbox.push.apple.com", token, payload);
  // A token is proven dead only when BOTH hosts call it a bad device token.
  // Anything involving a wrong environment key is a setup problem, never a
  // reason to delete the token.
  if (first === "retry-other-host" && second === "retry-other-host") return "dead";
  return second === "retry-other-host" || second === "wrong-env" ? "failed" : second;
}

