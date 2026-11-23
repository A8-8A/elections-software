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

/** Major is free text; these are only suggestions offered while typing. */
export const MAJOR_SUGGESTIONS = ['Chemical', 'Industrial', 'Computer', 'Electrical', 'Mechatronics', 'Petroleum', 'Mechanical', 'Civil']

export type Year = (typeof YEARS)[number]['value']
export const yearLabel = (v: string) => YEARS.find((y) => y.value === v)?.label ?? v

export const OUTCOMES = [
  { value: 'CONFIRMED', label: 'Confirmed' },
  { value: 'UNDECIDED', label: 'Undecided' },
  { value: 'DECLINED', label: 'Declined' },
  { value: 'NO_ANSWER', label: 'No answer' },
] as const
export type Outcome = (typeof OUTCOMES)[number]['value']
export const outcomeLabel = (v: string | null) => (v ? OUTCOMES.find((o) => o.value === v)?.label ?? v : 'Not followed up')

export const METHODS = [
  { value: 'CALL', label: 'Call' },
  { value: 'MESSAGE', label: 'Message' },
  { value: 'IN_PERSON', label: 'In person' },
] as const
export type ContactMethod = (typeof METHODS)[number]['value']
export const methodLabel = (v: string) => METHODS.find((m) => m.value === v)?.label ?? v

export type FollowUp = {
  id: number
  followUpDate: string
  contactMethod: ContactMethod
  outcome: Outcome
  note: string | null
  madeById: number
  madeByName: string
}

export type OwnVoter = {
  id: number
  fullName: string
  phone: string
  yearOfStudy: Year
  major: string | null
  createdAt: string
  followUpCount: number
  latestOutcome: Outcome | null
  latestNote: string | null
}

export type OwnEquipment = {
  allocationId: number
  name: string
  category: string
  checkoutAt: string
  expectedReturnAt: string
  overdue: boolean
}

export type PromoterSummary = { displayName: string; totalSubmitted: number; recent: OwnVoter[]; equipment: OwnEquipment[] }

export type VoterView = {
  id: number
  fullName: string
  phone: string
  phoneNormalized: string
  yearOfStudy: Year
  major: string | null
  promoterId: number
  promoterName: string
  promoterEmail: string | null
  promoterPhone: string | null
  source: 'FORM' | 'IMPORT'
  createdAt: string
  followUpCount: number
  latestOutcome: Outcome | null
  latestFollowUpAt: string | null
  latestNote: string | null
}

export type Page<T> = { items: T[]; page: number; size: number; total: number }

export type LeaderboardEntry = {
  rank: number
  promoterId: number
  name: string
  email: string | null
  votes: number
  confirmed: number
  followedUp: number
  declined: number
  lastActivity: string | null
}

export type Count = { key: string; label: string; value: number }
export type DayCount = { date: string; votes: number; followUps: number }

export type Stats = {
  uniqueVotes: number
  votesToday: number
  votesLast7Days: number
  withNotes: number
  followedUp: number
  approvedPromoters: number
  activePromoters: number
  byYear: Count[]
  byMajor: Count[]
  byOutcome: Count[]
  timeline: DayCount[]
  topPromoters: LeaderboardEntry[]
}

/** APPROVED = active, REJECTED = revoked by an admin */
export type PromoterStatus = 'APPROVED' | 'REJECTED'

export type PromoterView = {
  id: number
  firstName: string
  lastName: string
  email: string
  phone: string
  status: PromoterStatus
  createdAt: string
  reviewedAt: string | null
  reviewedById: number
  reviewedByName: string
  votes: number
}

export type ImportResult = {
  imported: number
  skipped: number
  duplicatesDetected: number
  errors: { row: number; reason: string }[]
}

// ------------------------------------------------------------------ money & equipment

export const CURRENCIES = ['USD', 'LBP'] as const
export type Currency = (typeof CURRENCIES)[number]
export type Totals = Record<Currency, number>

export type SponsorView = {
  id: number
  firstName: string
  lastName: string
  phone: string | null
  email: string | null
  createdAt: string
  given: Totals
  sponsorships: number
  itemsLent: number
}

export type SponsorshipView = {
  id: number
  sponsorId: number
  sponsorName: string
  amount: number
  currency: Currency
  receivedOn: string
  equipmentId: number | null
  equipmentName: string | null
  note: string | null
  recordedBy: string
}

export const EXPENSE_CATEGORIES = [
  { value: 'PRINTING', label: 'Printing' },
  { value: 'SUPPLIES', label: 'Supplies' },
  { value: 'FOOD', label: 'Food' },
  { value: 'TRANSPORT', label: 'Transport' },
  { value: 'EQUIPMENT', label: 'Equipment' },
  { value: 'OTHER', label: 'Other' },
] as const
export type ExpenseCategory = (typeof EXPENSE_CATEGORIES)[number]['value']
export const categoryLabel = (v: string) => EXPENSE_CATEGORIES.find((c) => c.value === v)?.label ?? v

export type ExpenseView = {
  id: number
  description: string
  amount: number
  currency: Currency
  category: ExpenseCategory
  spentOn: string
  equipmentId: number | null
  equipmentName: string | null
  recordedBy: string
}

export type CurrencyTotals = {
  currency: Currency
  received: number
  earmarked: number
  spent: number
  spentOnEquipment: number
  balance: number
}

export type FinanceSummary = { currencies: CurrencyTotals[]; sponsors: number; equipment: number; checkedOut: number; overdue: number }

export const CONDITIONS = [
  { value: 'NEW', label: 'New' },
  { value: 'GOOD', label: 'Good' },
  { value: 'FAIR', label: 'Fair' },
  { value: 'DAMAGED', label: 'Damaged' },
] as const
export type Condition = (typeof CONDITIONS)[number]['value']

export const OWNERSHIP = [
  { value: 'OWNED', label: 'Owned' },
  { value: 'BORROWED', label: 'Borrowed' },
  { value: 'RENTED', label: 'Rented' },
] as const
export type OwnershipType = (typeof OWNERSHIP)[number]['value']
export const labelOf = (list: readonly { value: string; label: string }[], v: string) => list.find((x) => x.value === v)?.label ?? v

export type AllocationView = {
  id: number
  equipmentId: number
  equipmentName: string
  promoterId: number
  promoterName: string
  promoterPhone: string
  checkoutAt: string
  expectedReturnAt: string
  returnedAt: string | null
  overdue: boolean
}

export type EquipmentView = {
  id: number
  name: string
  category: string
  condition: Condition
  ownershipType: OwnershipType
  lentBySponsorId: number | null
  lentByName: string | null
  status: 'AVAILABLE' | 'CHECKED_OUT' | 'OVERDUE'
  current: AllocationView | null
  next: AllocationView | null
  bookings: number
  funded: Totals
  spent: Totals
}
