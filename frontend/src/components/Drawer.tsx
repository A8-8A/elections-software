import { useEffect, type ReactNode } from 'react'
import { motion } from 'framer-motion'
import { X } from 'lucide-react'

/** Right-side panel used for details and forms. Wrap in <AnimatePresence> to animate in and out. */
export function Drawer({ title, subtitle, onClose, children, footer }: {
  title: string
  subtitle?: ReactNode
  onClose: () => void
  children: ReactNode
  footer?: ReactNode
}) {
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && onClose()
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [onClose])

  return (
    <>
      <motion.div className="fixed inset-0 bg-slate-900/30 backdrop-blur-sm z-40" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} onClick={onClose} />
      <motion.aside role="dialog" aria-label={title}
        className="fixed right-0 top-0 bottom-0 w-full sm:w-[460px] bg-surface border-l border-line z-50 flex flex-col"
        initial={{ x: '100%' }} animate={{ x: 0 }} exit={{ x: '100%' }} transition={{ type: 'spring', stiffness: 320, damping: 34 }}>
        <div className="flex items-center justify-between gap-3 px-5 h-16 border-b border-line shrink-0">
          <div className="min-w-0">
            <h2 className="font-semibold truncate">{title}</h2>
            {subtitle && <p className="text-xs text-ink-3 truncate">{subtitle}</p>}
          </div>
          <button onClick={onClose} className="text-ink-3 hover:text-ink cursor-pointer" aria-label="Close"><X className="size-5" /></button>
        </div>
        <div className="flex-1 overflow-y-auto p-5 space-y-5 scrollbar-thin">{children}</div>
        {footer && <div className="p-5 border-t border-line shrink-0">{footer}</div>}
      </motion.aside>
    </>
  )
}
