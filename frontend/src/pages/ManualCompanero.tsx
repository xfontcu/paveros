import {
  Play,
  Square,
  AlertTriangle,
  Clock,
  Shield,
  Heart,
  Star,
  Brain,
  Users,
} from 'lucide-react'
import { useTranslation } from 'react-i18next'

export default function ManualCompanero() {
  const { t } = useTranslation('manualCompanero')
  return (
    <>
      {/* Print-friendly styles */}
      <style>{`
        @media print {
          body { background: white !important; color: black !important; }
          .no-print { display: none !important; }
          .print-break { page-break-before: always; }
          * { color: black !important; background: white !important; border-color: #ccc !important; }
        }
      `}</style>

      <div className="min-h-screen bg-slate-900 text-white p-6 lg:p-12 space-y-12">
        {/* Title */}
        <header className="text-center space-y-4">
          <h1 className="text-5xl lg:text-6xl font-extrabold tracking-tight">
            {t('manualCompanero.title')}
          </h1>
          <p className="text-2xl lg:text-3xl text-slate-300">
            {t('manualCompanero.subtitle')}
          </p>
        </header>

        {/* Section 1: Los 3 Botones */}
        <section className="space-y-8">
          <SectionTitle icon={<Play className="w-10 h-10" />} title={t('section1Title')} />

          <div className="grid grid-cols-1 md:grid-cols-3 gap-8">
            {/* START */}
            <div className="bg-green-800 border-4 border-green-400 rounded-3xl p-8 text-center space-y-4">
              <Play className="w-20 h-20 mx-auto text-green-300" />
              <h3 className="text-4xl font-bold">START</h3>
              <p className="text-2xl">
                {t('section1StartDesc')}
              </p>
            </div>

            {/* END */}
            <div className="bg-blue-800 border-4 border-blue-400 rounded-3xl p-8 text-center space-y-4">
              <Square className="w-20 h-20 mx-auto text-blue-300" />
              <h3 className="text-4xl font-bold">END</h3>
              <p className="text-2xl">
                {t('section1EndDesc')}
              </p>
            </div>

            {/* INCIDENT */}
            <div className="bg-red-800 border-4 border-red-400 rounded-3xl p-8 text-center space-y-4">
              <AlertTriangle className="w-20 h-20 mx-auto text-red-300" />
              <h3 className="text-4xl font-bold">INCIDENT</h3>
              <p className="text-2xl">
                {t('section1IncidentDesc')}
              </p>
            </div>
          </div>

          <div className="bg-slate-800 border-2 border-slate-600 rounded-2xl p-6">
            <p className="text-2xl text-center text-slate-300">
              <Shield className="w-8 h-8 inline-block mr-2 text-blue-400" />
              {t('section1Note')}
            </p>
          </div>
        </section>

        {/* Section 2: Tu Turno */}
        <section className="space-y-8 print-break">
          <SectionTitle icon={<Clock className="w-10 h-10" />} title={t('manualCompanero.tuTurno')} />

          <div className="grid grid-cols-1 md:grid-cols-3 gap-8">
            <ShiftCard
              label={t('shiftMorning')}
              hours="06:00 - 14:00"
              color="bg-yellow-700 border-yellow-400"
              iconColor="text-yellow-300"
            />
            <ShiftCard
              label={t('shiftAfternoon')}
              hours="14:00 - 22:00"
              color="bg-orange-700 border-orange-400"
              iconColor="text-orange-300"
            />
            <ShiftCard
              label={t('shiftNight')}
              hours="22:00 - 06:00"
              color="bg-indigo-700 border-indigo-400"
              iconColor="text-indigo-300"
            />
          </div>

          <div className="bg-slate-800 border-2 border-slate-600 rounded-2xl p-6">
            <p className="text-2xl text-center text-slate-300">
              <Clock className="w-8 h-8 inline-block mr-2 text-blue-400" />
              {t('section2Note')}
            </p>
          </div>
        </section>

        {/* Section 3: Calidad */}
        <section className="space-y-8 print-break">
          <SectionTitle icon={<Shield className="w-10 h-10" />} title={t('section3Title')} />

          <div className="space-y-6">
            <InfoCard
              icon={<AlertTriangle className="w-12 h-12 text-red-400" />}
              text={t('section3Card1')}
              bgColor="bg-red-900/50 border-red-700"
            />
            <InfoCard
              icon={<Shield className="w-12 h-12 text-green-400" />}
              text={t('section3Card2')}
              bgColor="bg-green-900/50 border-green-700"
            />
            <InfoCard
              icon={<Star className="w-12 h-12 text-yellow-400" />}
              text={t('section3Card3')}
              bgColor="bg-yellow-900/50 border-yellow-700"
            />
          </div>
        </section>

        {/* Section 4: PGO */}
        <section className="space-y-8 print-break">
          <SectionTitle icon={<Heart className="w-10 h-10" />} title={t('section4Title')} />

          <div className="grid grid-cols-1 md:grid-cols-3 gap-8">
            <PillarCard
              icon={<Shield className="w-16 h-16 text-blue-400" />}
              title={t('section4Pillar1')}
              desc={t('section4Pillar1Desc')}
              color="bg-blue-900/60 border-blue-500"
            />
            <PillarCard
              icon={<Heart className="w-16 h-16 text-pink-400" />}
              title={t('felicidadDelCliente')}
              desc={t('section4Pillar2Desc')}
              color="bg-pink-900/60 border-pink-500"
            />
            <PillarCard
              icon={<Users className="w-16 h-16 text-green-400" />}
              title={t('section4Pillar3')}
              desc={t('section4Pillar3Desc')}
              color="bg-green-900/60 border-green-500"
            />
          </div>

          <div className="space-y-4">
            <div className="bg-slate-800 border-2 border-slate-600 rounded-2xl p-6">
              <p className="text-2xl text-center">
                <Heart className="w-8 h-8 inline-block mr-2 text-pink-400" />
                {t('section4Card1')}
              </p>
            </div>
            <div className="bg-slate-800 border-2 border-slate-600 rounded-2xl p-6">
              <p className="text-2xl text-center">
                <Star className="w-8 h-8 inline-block mr-2 text-yellow-400" />
                {t('section4Card2')}
              </p>
            </div>
          </div>
        </section>

        {/* Section 5: ILUO */}
        <section className="space-y-8 print-break">
          <SectionTitle icon={<Brain className="w-10 h-10" />} title={t('iluoTuNivel')} />

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
            <IluoCard letter="I" name={t('iluoI')} desc={t('iluoIDesc')} color="bg-gray-700 border-gray-400" />
            <IluoCard letter="L" name={t('iluoL')} desc={t('iluoLDesc')} color="bg-yellow-700 border-yellow-400" />
            <IluoCard letter="U" name={t('iluoU')} desc={t('iluoUDesc')} color="bg-green-700 border-green-400" />
            <IluoCard letter="O" name={t('iluoO')} desc={t('iluoODesc')} color="bg-amber-700 border-amber-400" />
          </div>
        </section>

        {/* Section 6: Fatiga */}
        <section className="space-y-8 print-break">
          <SectionTitle icon={<Brain className="w-10 h-10" />} title={t('section6Title')} />

          <div className="space-y-6">
            <InfoCard
              icon={<Shield className="w-12 h-12 text-blue-400" />}
              text={t('section6Card1')}
              bgColor="bg-blue-900/50 border-blue-700"
            />
            <InfoCard
              icon={<Clock className="w-12 h-12 text-yellow-400" />}
              text={t('section6Card2')}
              bgColor="bg-yellow-900/50 border-yellow-700"
            />
            <InfoCard
              icon={<Heart className="w-12 h-12 text-green-400" />}
              text={t('section6Card3')}
              bgColor="bg-green-900/50 border-green-700"
            />
          </div>
        </section>

        {/* Footer */}
        <footer className="text-center text-slate-500 text-xl pt-8 border-t border-slate-700">
          {t('footer')}
        </footer>
      </div>
    </>
  )
}

/* ── Subcomponents ── */

function SectionTitle({ icon, title }: { icon: React.ReactNode; title: string }) {
  return (
    <div className="flex items-center gap-4">
      <div className="text-blue-400">{icon}</div>
      <h2 className="text-3xl lg:text-4xl font-bold">{title}</h2>
    </div>
  )
}

function ShiftCard({ label, hours, color, iconColor }: { label: string; hours: string; color: string; iconColor: string }) {
  return (
    <div className={`${color} border-4 rounded-3xl p-8 text-center space-y-4`}>
      <Clock className={`w-16 h-16 mx-auto ${iconColor}`} />
      <h3 className="text-3xl font-bold">{label}</h3>
      <p className="text-2xl font-mono">{hours}</p>
    </div>
  )
}

function InfoCard({ icon, text, bgColor }: { icon: React.ReactNode; text: string; bgColor: string }) {
  return (
    <div className={`${bgColor} border-2 rounded-2xl p-6 flex items-center gap-6`}>
      {icon}
      <p className="text-2xl lg:text-3xl font-semibold">{text}</p>
    </div>
  )
}

function PillarCard({ icon, title, desc, color }: { icon: React.ReactNode; title: string; desc: string; color: string }) {
  return (
    <div className={`${color} border-4 rounded-3xl p-8 text-center space-y-4`}>
      <div className="flex justify-center">{icon}</div>
      <h3 className="text-3xl font-bold">{title}</h3>
      <p className="text-2xl text-slate-300">{desc}</p>
    </div>
  )
}

function IluoCard({ letter, name, desc, color }: { letter: string; name: string; desc: string; color: string }) {
  return (
    <div className={`${color} border-4 rounded-3xl p-8 text-center space-y-3`}>
      <div className="text-5xl font-black">{letter}</div>
      <h3 className="text-2xl font-bold">{name}</h3>
      <p className="text-xl text-slate-300">{desc}</p>
    </div>
  )
}
