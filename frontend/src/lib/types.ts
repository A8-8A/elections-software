export type Role = 'ADMIN' | 'PROMOTER'

export type SessionUser = { id: number; role: Role; email: string; displayName: string }

export const YEARS = [
  { value: 'UNKNOWN', label: 'Unknown' },
  { value: 'FIRST', label: 'First' },
  { value: 'SECOND', label: 'Second' },
  { value: 'THIRD', label: 'Third' },
  { value: 'FOURTH', label: 'Fourth' },
  { value: 'FIFTH', label: 'Fifth' },
] as const

export const MAJORS = [
  { value: 'UNKNOWN', label: 'Unknown' },
  { value: 'CHEMICAL', label: 'Chemical' },
  { value: 'INDUSTRIAL', label: 'Industrial' },
  { value: 'COMPUTER', label: 'Computer' },
  { value: 'ELECTRICAL', label: 'Electrical' },
  { value: 'MECHATRONICS', label: 'Mechatronics' },
  { value: 'PETROLEUM', label: 'Petroleum' },
  { value: 'MECHANICAL', label: 'Mechanical' },
] as const

export type Year = (typeof YEARS)[number]['value']
export type Major = (typeof MAJORS)[number]['value']

export const yearLabel = (v: string) => YEARS.find((y) => y.value === v)?.label ?? v
export const majorLabel = (v: string) => MAJORS.find((m) => m.value === v)?.label ?? v

export type OwnVoter = {
  id: number
  fullName: string
  phone: string
  yearOfStudy: Year
  major: Major
  comment: string | null
  createdAt: string
}

export type PromoterSummary = { displayName: string; totalSubmitted: number; recent: OwnVoter[] }

export type VoterView = {
  id: number
  fullName: string
  phone: string
  phoneNormalized: string
  yearOfStudy: Year
  major: Major
  comment: string | null
  promoterId: number | null
  promoterName: string
  promoterEmail: string | null
  promoterPhone: string | null
  source: 'FORM' | 'IMPORT'
  createdAt: string
  duplicate: boolean
  originalId: number | null
  originalPromoterName: string | null
  duplicateGroupSize: number
}

export type Page<T> = { items: T[]; page: number; size: number; total: number }

export type LeaderboardEntry = {
  rank: number
  promoterId: number
  name: string
  email: string | null
  votes: number
  duplicates: number
  totalSubmitted: number
  lastActivity: string | null
}

export type Count = { key: string; label: string; value: number }
export type DayCount = { date: string; votes: number; duplicates: number }

export type Stats = {
  uniqueVotes: number
  totalEntries: number
  duplicateEntries: number
  duplicateGroups: number
  votesToday: number
  votesLast7Days: number
  withComments: number
  approvedPromoters: number
  activePromoters: number
  pendingApprovals: number
  byYear: Count[]
  byMajor: Count[]
  timeline: DayCount[]
  topPromoters: LeaderboardEntry[]
}

export type DuplicateGroup = { phoneNormalized: string; entries: VoterView[] }

export type UserStatus = 'PENDING' | 'APPROVED' | 'REJECTED'

export type UserView = {
  id: number
  firstName: string
  lastName: string
  email: string
  phone: string
  emailVerified: boolean
  status: UserStatus
  createdAt: string
  reviewedAt: string | null
}

export type ImportResult = {
  imported: number
  skipped: number
  duplicatesDetected: number
  errors: { row: number; reason: string }[]
}
