import type { ButtonHTMLAttributes, ReactNode } from "react";
import "./ticket-button.css";

type Props = ButtonHTMLAttributes<HTMLButtonElement> & {
  leading: ReactNode;
  children: ReactNode;
};

// Two visual halves remain one keyboard target and one action.
export function TicketButton({ leading, children, className = "", type = "button", ...props }: Props) {
  return (
    <button {...props} type={type} className={`button ticket-button ${className}`}>
      <span className="ticket-half ticket-stub" aria-hidden="true">{leading}</span>
      <span className="ticket-half ticket-label">{children}</span>
    </button>
  );
}
