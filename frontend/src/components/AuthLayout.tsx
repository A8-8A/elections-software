import { motion } from 'framer-motion'
import type { ReactNode } from 'react'
import { Logo } from './ui'

export function AuthLayout({ title, subtitle, children, footer }: { title: string; subtitle?: string; children: ReactNode; footer?: ReactNode }) {
  return (
    <div className="min-h-screen bg-mesh grid lg:grid-cols-2">
      <div className="hidden lg:flex flex-col justify-between p-12 border-r border-line/60 relative overflow-hidden">
        <Logo />
        <div className="relative z-10 max-w-md">
          <h2 className="text-4xl font-semibold tracking-tight leading-tight">
            Every conversation <span className="bg-gradient-to-r from-accent to-series-1 bg-clip-text text-transparent">counts.</span>
          </h2>
          <p className="mt-4 text-ink-2 leading-relaxed">
            The private workspace for our promoter team. Log the supporters you reach, and watch the momentum build.
          </p>
        </div>
        <p className="text-xs text-ink-3">Access is limited to approved team members.</p>
        <div className="absolute -bottom-40 -right-40 size-[32rem] rounded-full bg-accent/10 blur-3xl" />
      </div>
      <div className="flex flex-col items-center justify-center p-4 sm:p-8">
        <motion.div
          initial={{ opacity: 0, y: 12 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.35, ease: 'easeOut' }}
          className="w-full max-w-md"
        >
          <Logo className="lg:hidden mb-8 justify-center" />
          <div className="glass rounded-3xl p-6 sm:p-8 shadow-2xl shadow-black/40">
            <h1 className="text-2xl font-semibold tracking-tight">{title}</h1>
            {subtitle && <p className="text-sm text-ink-2 mt-1.5">{subtitle}</p>}
            <div className="mt-6">{children}</div>
          </div>
          {footer && <div className="mt-6 text-center text-sm text-ink-2">{footer}</div>}
        </motion.div>
      </div>
    </div>
  )
}
