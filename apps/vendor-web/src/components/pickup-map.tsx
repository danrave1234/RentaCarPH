"use client";

import { useEffect, useRef, useState } from "react";
import maplibregl from "maplibre-gl";
import "maplibre-gl/dist/maplibre-gl.css";
import { CEBU_CENTER, OPENFREEMAP_STYLE_URL } from "@rentacarph/shared";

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
  const map = useRef<maplibregl.Map | null>(null);
  const marker = useRef<maplibregl.Marker | null>(null);
  const pick = useRef(onPick);
  const [error, setError] = useState(false);
  useEffect(() => {
    pick.current = onPick;
  }, [onPick]);
  useEffect(() => {
    if (!element.current) return;
    try {
      const instance = new maplibregl.Map({
        container: element.current,
        style: OPENFREEMAP_STYLE_URL,
        center: [CEBU_CENTER.lng, CEBU_CENTER.lat],
        zoom: 13,
      });
      map.current = instance;
      const pin = new maplibregl.Marker({ color: "#b91c1c", draggable: true })
        .setLngLat([CEBU_CENTER.lng, CEBU_CENTER.lat])
        .addTo(instance);
      marker.current = pin;
      instance.addControl(new maplibregl.NavigationControl({ showCompass: false }));
      instance.on("click", (e) => pick.current(e.lngLat.lat, e.lngLat.lng));
      instance.on("error", () => setError(true));
      instance.on("idle", () => {
        if (instance.isStyleLoaded()) setError(false);
      });
      pin.on("dragend", () => {
        const point = pin.getLngLat();
        pick.current(point.lat, point.lng);
      });
      return () => {
        pin.remove();
        instance.remove();
        marker.current = null;
        map.current = null;
      };
    } catch {
      setError(true);
    }
  }, []);
  useEffect(() => {
    if (!Number.isFinite(lat) || !Number.isFinite(lng) || Math.abs(lat) > 90 || Math.abs(lng) > 180)
      return;
    marker.current?.setLngLat([lng, lat]);
    map.current?.easeTo({ center: [lng, lat], duration: 250 });
  }, [lat, lng]);
  return (
    <div className="map-block">
      <div ref={element} className="map" aria-label="Cebu pickup map" />
      {error && <small>Map unavailable. You can enter pickup coordinates below.</small>}
    </div>
  );
}
