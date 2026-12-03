import { Footer, Header } from "@/components/site-shell";
import { WelcomeSnow } from "@/components/welcome-snow";

export default function JournalLayout({ children }: { children: React.ReactNode }) {
  return <><div id="top" /><Header /><main id="main-content">{children}</main><Footer /><WelcomeSnow /></>;
}
