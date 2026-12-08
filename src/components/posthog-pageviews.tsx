"use client";

import { useEffect } from "react";
import { usePathname } from "next/navigation";
import posthog from "posthog-js";
import { pageFromPath, pagePaths } from "@/features/book-one/navigation";

export function PostHogPageViews() {
  const pathname = usePathname();

  useEffect(() => {
    if (!process.env.NEXT_PUBLIC_POSTHOG_PROJECT_TOKEN) return;

    const page = pageFromPath(pathname);
    const canonicalPath = pagePaths[page];

    posthog.capture("$pageview", {
      $current_url: `${window.location.origin}${canonicalPath}`,
      page_name: page,
    });
  }, [pathname]);

  return null;
}
