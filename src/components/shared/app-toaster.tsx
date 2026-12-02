"use client";

import { Toaster } from "react-hot-toast";

export function AppToaster() {
  return <Toaster position="top-center" toastOptions={{ duration: 4500, style: { border: "1px solid #e4def2", borderRadius: 14, background: "#fff", color: "#211b32", fontFamily: "var(--font-sans)" } }} />;
}
