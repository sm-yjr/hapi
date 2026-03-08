import type { AgentType } from './types'
import { useTranslation } from '@/lib/use-translation'

const EFFORT_OPTIONS = [
    { value: 'low', label: 'Low' },
    { value: 'medium', label: 'Medium' },
    { value: 'high', label: 'High' },
] as const

export function EffortSelector(props: {
    agent: AgentType
    effort: string
    isDisabled: boolean
    onEffortChange: (value: string) => void
}) {
    const { t } = useTranslation()
    if (props.agent !== 'codex') {
        return null
    }

    const datalistId = 'codex-effort-options'

    return (
        <div className="flex flex-col gap-1.5 px-3 py-3">
            <label className="text-xs font-medium text-[var(--app-hint)]">
                {t('newSession.effort')}{' '}
                <span className="font-normal">({t('newSession.effort.optional')})</span>
            </label>
            <input
                list={datalistId}
                value={props.effort}
                onChange={(e) => props.onEffortChange(e.target.value)}
                disabled={props.isDisabled}
                className="w-full px-3 py-2 text-sm rounded-lg border border-[var(--app-divider)] bg-[var(--app-bg)] text-[var(--app-text)] focus:outline-none focus:ring-2 focus:ring-[var(--app-link)] disabled:opacity-50"
                placeholder="medium"
                autoComplete="off"
                spellCheck={false}
            />
            <datalist id={datalistId}>
                {EFFORT_OPTIONS.map((option) => (
                    <option key={option.value} value={option.value}>
                        {option.label}
                    </option>
                ))}
            </datalist>
        </div>
    )
}
