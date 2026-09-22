import "server-only";

import { headers } from "next/headers";
import { ON_BEHALF_OF_HEADER } from "@/lib/staff/assisted-customer";
import { trustedClientAddress } from "./client-address";

export interface ApiRequestOptions {
  body?: unknown;
  token?: string;
  signal?: AbortSignal;
  method?: string;
  bytes?: Uint8Array;
  contentType?: string;
  expectedActor?: string;
  // The customer a staff member books for; the backend authorizes the staff role and branch.
  onBehalfOf?: string;
  // Reads that never change per visitor (the inspection catalogue) may be cached for this many seconds, so the page
  // that shows them can be generated ahead of time.
  revalidateSeconds?: number;
}

export async function requestApi(
  path: string,
  deadlineMs: number,
  options: ApiRequestOptions = {},
) {
  const origin = process.env.API_BASE_URL;

  if (!origin) {
    throw new Error("API_BASE_URL is required.");
  }

  // A cached answer is shared by every visitor, so it must never carry one visitor's identity.
  const carriesActor = Boolean(options.token || options.expectedActor || options.onBehalfOf);
  if (options.revalidateSeconds !== undefined && carriesActor) {
    throw new Error("A cached upstream read cannot carry a token or actor.");
  }

  const signal = AbortSignal.any([
    AbortSignal.timeout(deadlineMs),
    ...(options.signal ? [options.signal] : []),
  ]);
  const clientHeader = process.env.TRUSTED_CLIENT_IP_HEADER;
  const cached = options.revalidateSeconds !== undefined;
  // Reading the request headers would make the page dynamic, so a cached read does not forward the client address.
  const clientAddress =
    clientHeader && !cached ? trustedClientAddress(await headers(), clientHeader) : null;
  let body: BodyInit | undefined;
  if (options.body) {
    body = JSON.stringify(options.body);
  }
  if (options.bytes) {
    body = Buffer.from(options.bytes);
  }
  const response = await fetch(new URL(path, origin), {
    method: options.method ?? "GET",
    headers: {
      Accept: "application/json",
      ...(options.body ? { "Content-Type": "application/json" } : {}),
      ...(options.bytes
        ? { "Content-Type": options.contentType ?? "application/octet-stream" }
        : {}),
      ...(options.token ? { Authorization: `Bearer ${options.token}` } : {}),
      ...(options.expectedActor ? { "X-Expected-Actor": options.expectedActor } : {}),
      ...(options.onBehalfOf ? { [ON_BEHALF_OF_HEADER]: options.onBehalfOf } : {}),
      ...(clientAddress ? { "X-Forwarded-For": clientAddress } : {}),
    },
    body,
    ...(cached
      ? { next: { revalidate: options.revalidateSeconds } }
      : { cache: "no-store" as const }),
    // A redirect fails the request instead of being followed, so the token never goes to another address.
    redirect: "error",
    signal,
  });

  // Keep the same deadline active while the feature consumes the response body.
  return { response, signal };
}
