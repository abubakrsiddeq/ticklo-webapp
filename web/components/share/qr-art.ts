/**
 * D-091: the event link's QR code with the TickLO mark in the middle, drawn in
 * the browser. Error correction H (30 %) keeps it scannable with the mark on
 * top; the mark's white plate covers under 6 % of the code.
 */
import QRCode from "qrcode";
import { qrRunsPath } from "@/lib/print/qr-matrix";

export const QR_DARK = "#0B1F3A";
export const LOGO_SRC = "/brand/ticklo-mark.png";
const LOGO_ASPECT = 366 / 512; // height / width of ticklo-mark.png
const MARGIN = 2; // quiet zone in modules

/** Everything in module units, quiet zone included. */
export interface QrArt {
  total: number;
  path: string;
  plate: { x: number; y: number; size: number; r: number };
  logo: { x: number; y: number; w: number; h: number };
}

export function qrArt(url: string): QrArt {
  const { size, data } = QRCode.create(url, { errorCorrectionLevel: "H" }).modules;
  const path = qrRunsPath({ size, dark: (r, c) => Boolean(data[r * size + c]) }, MARGIN);
  const total = size + MARGIN * 2;
  // QR sizes are odd, so an odd plate sits exactly on the module grid
  let plateSize = Math.round(size * 0.24);
  if (plateSize % 2 === 0) plateSize += 1;
  const plateXY = (total - plateSize) / 2;
  const w = plateSize - 1.6;
  const h = w * LOGO_ASPECT;
  return {
    total,
    path,
    plate: { x: plateXY, y: plateXY, size: plateSize, r: 1.2 },
    logo: { x: (total - w) / 2, y: (total - h) / 2, w, h },
  };
}

/** A self-contained SVG file (the mark is embedded), for printing at any size. */
export function qrSvgFile(a: QrArt, logoDataUrl: string, px = 1024): string {
  const { plate: p, logo: l } = a;
  return [
    `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${a.total} ${a.total}" width="${px}" height="${px}">`,
    `<rect width="${a.total}" height="${a.total}" fill="#FFFFFF"/>`,
    `<path d="${a.path}" fill="${QR_DARK}" shape-rendering="crispEdges"/>`,
    `<rect x="${p.x}" y="${p.y}" width="${p.size}" height="${p.size}" rx="${p.r}" fill="#FFFFFF"/>`,
    `<image href="${logoDataUrl}" x="${l.x}" y="${l.y}" width="${l.w}" height="${l.h}"/>`,
    `</svg>`,
  ].join("");
}

function loadImage(src: string): Promise<HTMLImageElement> {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = () => reject(new Error(`Could not load ${src}`));
    img.src = src;
  });
}

/** PNG of the QR code, `px` wide. */
export async function qrPngBlob(a: QrArt, px = 1024): Promise<Blob> {
  const canvas = document.createElement("canvas");
  canvas.width = px;
  canvas.height = px;
  const ctx = canvas.getContext("2d");
  if (!ctx) throw new Error("Canvas is not supported");
  const k = px / a.total;
  ctx.fillStyle = "#FFFFFF";
  ctx.fillRect(0, 0, px, px);
  ctx.save();
  ctx.scale(k, k);
  ctx.fillStyle = QR_DARK;
  ctx.fill(new Path2D(a.path));
  const { plate: p, logo: l } = a;
  ctx.fillStyle = "#FFFFFF";
  ctx.beginPath();
  if (typeof ctx.roundRect === "function") ctx.roundRect(p.x, p.y, p.size, p.size, p.r);
  else ctx.rect(p.x, p.y, p.size, p.size);
  ctx.fill();
  ctx.restore();
  const logo = await loadImage(LOGO_SRC);
  ctx.imageSmoothingQuality = "high";
  ctx.drawImage(logo, l.x * k, l.y * k, l.w * k, l.h * k);
  return new Promise((resolve, reject) => canvas.toBlob((b) => (b ? resolve(b) : reject(new Error("Could not make the PNG"))), "image/png"));
}

/** The mark as a data URL, so the downloaded SVG works offline and in design tools. */
export async function logoDataUrl(): Promise<string> {
  const blob = await (await fetch(LOGO_SRC)).blob();
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result));
    reader.onerror = () => reject(reader.error);
    reader.readAsDataURL(blob);
  });
}

export function downloadBlob(blob: Blob, name: string) {
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = name;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
