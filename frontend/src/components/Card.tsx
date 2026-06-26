import type { ReactNode } from "react";

interface CardProps {
  title: string;
  subtitle?: string;
  right?: ReactNode;
  children?: ReactNode;
}

export function Card({ title, subtitle, right, children }: CardProps) {
  return (
    <div className="rounded-xl2 border border-neutral-200 bg-white p-6 shadow-card">
      <div className="flex items-start justify-between gap-4">
        <div>
          <h3 className="text-sm font-semibold tracking-tight text-neutral-900">{title}</h3>
          {subtitle && <p className="mt-0.5 text-xs text-neutral-500">{subtitle}</p>}
        </div>
        {right}
      </div>
      {children && <div className="mt-5">{children}</div>}
    </div>
  );
}

interface MetricProps {
  label: string;
  value: ReactNode;
  mono?: boolean;
}

export function Metric({ label, value, mono }: MetricProps) {
  return (
    <div className="flex items-center justify-between border-t border-neutral-100 py-2.5 first:border-t-0 first:pt-0">
      <span className="text-xs text-neutral-500">{label}</span>
      <span className={`text-sm text-neutral-900 ${mono ? "font-mono text-xs" : ""}`}>{value}</span>
    </div>
  );
}
