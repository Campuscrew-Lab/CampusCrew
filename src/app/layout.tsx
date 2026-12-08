import { PwaRegister } from "@/components/shared/pwa-controls";
import { AppToaster } from "@/components/shared/app-toaster";
import type { Metadata } from "next";
import "@fontsource-variable/plus-jakarta-sans/wght.css";
import "@fontsource-variable/tasa-orbiter/wght.css";
import "@fontsource-variable/eb-garamond/wght-italic.css";
import "./globals.css";
import "@/components/shared/brand-loader.css";
import "@/components/shared/edge-button.css";

export const metadata: Metadata = {
  title: "Campuscrew | Campus errands",
  icons: { apple: "/icons/icon-192.png" },
  description:
    "Get campus errands done and earn as a task runner. Payments protected by Stellar escrow.",
};

export default function RootLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en">
      <body>
        <PwaRegister />
        <AppToaster />
        {children}
      </body>
    </html>
  );
}
