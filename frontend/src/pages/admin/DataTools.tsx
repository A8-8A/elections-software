import { useRef, useState, type DragEvent } from 'react'
import { motion } from 'framer-motion'
import { AlertTriangle, CheckCircle2, Download, FileSpreadsheet, Upload } from 'lucide-react'
import { toast } from 'sonner'
import clsx from 'clsx'
import { Button, Card } from '../../components/ui'
import { api, download, errorMessage } from '../../lib/api'
import type { ImportResult } from '../../lib/types'
import { PageHeader } from './AdminLayout'

export default function DataTools() {
  const [exporting, setExporting] = useState<'export' | 'template' | null>(null)
  const [file, setFile] = useState<File | null>(null)
  const [dragging, setDragging] = useState(false)
  const [uploading, setUploading] = useState(false)
  const [result, setResult] = useState<ImportResult | null>(null)
  const inputRef = useRef<HTMLInputElement>(null)

  async function doExport(kind: 'export' | 'template') {
    setExporting(kind)
    try {
      if (kind === 'template') await download('/api/admin/import/template', 'votes-import-template.xlsx')
      else await download('/api/admin/export', 'votes.xlsx')
    } catch (e) {
      toast.error(errorMessage(e))
    } finally {
      setExporting(null)
    }
  }

  function pick(f: File | undefined) {
    if (!f) return
    if (!/\.xlsx?$/i.test(f.name)) {
      toast.error('Please choose an Excel file (.xlsx)')
      return
    }
    if (f.size > 5 * 1024 * 1024) {
      toast.error('File is too large (max 5 MB)')
      return
    }
    setFile(f)
    setResult(null)
  }

  function onDrop(e: DragEvent) {
    e.preventDefault()
    setDragging(false)
    pick(e.dataTransfer.files[0])
  }

  async function upload() {
    if (!file) return
    setUploading(true)
    try {
      const fd = new FormData()
      fd.append('file', file)
      const res = await api<ImportResult>('/api/admin/import', { method: 'POST', body: fd })
      setResult(res)
      setFile(null)
      if (inputRef.current) inputRef.current.value = ''
      toast.success(`Imported ${res.imported} voter${res.imported === 1 ? '' : 's'}`)
    } catch (e) {
      toast.error(errorMessage(e))
    } finally {
      setUploading(false)
    }
  }

  return (
    <>
      <PageHeader title="Import & Export" subtitle="Download the voter list as an Excel spreadsheet, or upload a spreadsheet to add voters in bulk." />
      <div className="grid lg:grid-cols-2 gap-4">
        <Card className="p-5 sm:p-6">
          <div className="size-11 rounded-xl bg-series-1/15 text-accent grid place-items-center"><Download className="size-5" /></div>
          <h2 className="font-semibold mt-4">Export to Excel</h2>
          <p className="text-sm text-ink-2 mt-1">
            One row per voter: name, phone, year, major, the promoter who brought them (name, email, phone) and their
            current status. Further sheets list every follow-up and the leaderboard.
          </p>
          <div className="flex flex-col sm:flex-row gap-2 mt-5">
            <Button loading={exporting === 'export'} icon={<FileSpreadsheet className="size-4" />} onClick={() => void doExport('export')}>Download spreadsheet</Button>
          </div>
        </Card>

        <Card className="p-5 sm:p-6">
          <div className="size-11 rounded-xl bg-accent/15 text-accent grid place-items-center"><Upload className="size-5" /></div>
          <h2 className="font-semibold mt-4">Import from Excel</h2>
          <p className="text-sm text-ink-2 mt-1">
            Needs at least <b>Name</b> and <b>Phone</b> columns. Optional: Year of Study, Major, Comment, Brought By, Promoter Email.
            Every voter must be brought by a promoter, so each row needs a Promoter Email or a Brought By that exactly matches a
            promoter's full name; other rows are skipped. Numbers already recorded, or repeated in the file, are skipped too.
            A Comment becomes the voter's first follow-up.
          </p>
          <button type="button" onClick={() => void doExport('template')} className="text-sm text-accent hover:underline mt-2 cursor-pointer">
            {exporting === 'template' ? 'Downloading…' : 'Download template'}
          </button>

          <div
            onDragOver={(e) => { e.preventDefault(); setDragging(true) }}
            onDragLeave={() => setDragging(false)}
            onDrop={onDrop}
            onClick={() => inputRef.current?.click()}
            role="button"
            tabIndex={0}
            onKeyDown={(e) => (e.key === 'Enter' || e.key === ' ') && inputRef.current?.click()}
            className={clsx('mt-4 rounded-2xl border-2 border-dashed p-6 text-center cursor-pointer transition-colors',
              dragging ? 'border-accent bg-accent/10' : 'border-line hover:border-ink-3 hover:bg-surface-2/50')}
          >
            <input ref={inputRef} type="file" accept=".xlsx,.xls,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" className="hidden"
              onChange={(e) => pick(e.target.files?.[0])} />
            <FileSpreadsheet className="size-8 mx-auto text-ink-3" />
            {file ? (
              <p className="mt-2 text-sm"><b>{file.name}</b> <span className="text-ink-3">({(file.size / 1024).toFixed(0)} KB)</span></p>
            ) : (
              <p className="mt-2 text-sm text-ink-2">Drop an .xlsx file here or <span className="text-accent">browse</span></p>
            )}
          </div>
          <Button className="w-full mt-3" disabled={!file} loading={uploading} icon={<Upload className="size-4" />} onClick={() => void upload()}>Upload & import</Button>

          {result && (
            <motion.div initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} className="mt-4 rounded-xl border border-line bg-surface-2 p-4 text-sm">
              <p className="flex items-center gap-2 font-medium"><CheckCircle2 className="size-4 text-good" />Import finished</p>
              <div className="grid grid-cols-3 gap-2 mt-3 text-center">
                <div><p className="text-xl font-semibold">{result.imported}</p><p className="text-[11px] text-ink-3">imported</p></div>
                <div><p className="text-xl font-semibold">{result.duplicatesDetected}</p><p className="text-[11px] text-ink-3">already approached (skipped)</p></div>
                <div><p className="text-xl font-semibold">{result.skipped}</p><p className="text-[11px] text-ink-3">skipped</p></div>
              </div>
              {result.errors.length > 0 && (
                <div className="mt-3 max-h-40 overflow-y-auto scrollbar-thin space-y-1">
                  {result.errors.map((e) => (
                    <p key={e.row} className="text-xs text-amber-800 flex gap-1.5"><AlertTriangle className="size-3.5 shrink-0" />Row {e.row}: {e.reason}</p>
                  ))}
                </div>
              )}
            </motion.div>
          )}
        </Card>
      </div>
    </>
  )
}
