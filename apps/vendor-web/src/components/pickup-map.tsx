"use client";

import { useEffect, useRef, useState } from "react";
import { CEBU_CENTER } from "@rentacarph/shared";

declare global {
  interface Window {
    initPickupMaps?: () => void;
    gm_authFailure?: () => void;
  }
}

const apiKey = process.env.NEXT_PUBLIC_GOOGLE_MAPS_API_KEY?.trim();
let scriptReady: Promise<typeof google.maps> | undefined;
let authorizationFailed = false;

function loadGoogleMaps(key: string) {
  if (authorizationFailed) return Promise.reject(new Error("Google Maps authorization failed"));
  if (scriptReady) return scriptReady;
  scriptReady = new Promise<typeof google.maps>((resolve, reject) => {
    const script = document.createElement("script");
    script.async = true;
    script.src = "https://maps.googleapis.com/maps/api/js?key=" + encodeURIComponent(key)
      + "&v=weekly&loading=async&callback=initPickupMaps";
    window.initPickupMaps = () => {
      delete window.initPickupMaps;
      resolve(google.maps);
    };
    window.gm_authFailure = () => {
      authorizationFailed = true;
      window.dispatchEvent(new Event("pickup-map-auth-failure"));
      reject(new Error("Google Maps authorization failed"));
    };
    script.onerror = () => {
      scriptReady = undefined;
      delete window.initPickupMaps;
      script.remove();
      reject(new Error("Google Maps could not load"));
    };
    document.head.append(script);
  });
  return scriptReady;
}

export default function PickupMap({
  lat,
  lng,
  onPick,
}: {
  lat: number;
  lng: number;
  onPick: (lat: number, lng: number) => void;
}) {
  const element = useRef<HTMLDivElement>(null);
  const [state, setState] = useState<"loading" | "ready" | "error">(apiKey ? "loading" : "error");
  const map = useRef<google.maps.Map | null>(null);
  const marker = useRef<google.maps.Marker | null>(null);
  const pick = useRef(onPick);
  useEffect(() => {
    pick.current = onPick;
  }, [onPick]);

  useEffect(() => {
    if (!apiKey) return;
    let active = true;
    const listeners: google.maps.MapsEventListener[] = [];
    const fail = () => { if (active) setState("error"); };
    window.addEventListener("pickup-map-auth-failure", fail);
    void loadGoogleMaps(apiKey).then((maps) => {
      if (!active || !element.current || authorizationFailed) return;
      const instance = new maps.Map(element.current, { center: CEBU_CENTER, zoom: 13 });
      const pin = new maps.Marker({ map: instance, position: CEBU_CENTER, draggable: true });
      map.current = instance;
      marker.current = pin;
      function select(event: google.maps.MapMouseEvent) {
        if (event.latLng) pick.current(event.latLng.lat(), event.latLng.lng());
      }
      listeners.push(instance.addListener("click", select), pin.addListener("dragend", select));
      setState("ready");
    }).catch(fail);
    return () => {
      active = false;
      window.removeEventListener("pickup-map-auth-failure", fail);
      for (const listener of listeners) listener.remove();
      marker.current?.setMap(null);
      marker.current = null;
      map.current = null;
    };
  }, []);
  useEffect(() => {
    if (state !== "ready" || !Number.isFinite(lat) || !Number.isFinite(lng)
      || Math.abs(lat) > 90 || Math.abs(lng) > 180) return;
    marker.current?.setPosition({ lat, lng });
    map.current?.panTo({ lat, lng });
  }, [lat, lng, state]);

  if (state === "error") {
    return <p role="status">Map unavailable. Enter pickup coordinates below.</p>;
  }
  return (
    <div
      ref={element}
      className={state === "loading" ? "map skeleton" : "map"}
      aria-label={state === "loading" ? "Loading Google Map" : "Cebu pickup map"}
      aria-busy={state === "loading"}
    />
  );
}
