import { toast } from "react-hot-toast";

export function confirmToast(message: string, confirmLabel: string) {
  return new Promise<boolean>((resolve) => {
    toast.custom((t) => (
      <div className="action-toast" role="dialog" aria-label="Confirm action">
        <p>{message}</p>
        <div>
          <button type="button" className="button button-secondary" onClick={() => { toast.dismiss(t.id); resolve(false); }}>Cancel</button>
          <button type="button" className="button button-primary" onClick={() => { toast.dismiss(t.id); resolve(true); }}>{confirmLabel}</button>
        </div>
      </div>
    ), { duration: Infinity });
  });
}
