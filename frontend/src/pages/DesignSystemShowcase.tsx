import Button from '../components/ui/Button'
import Card from '../components/ui/Card'
import Input from '../components/ui/Input'
import {
  Factory,
  CheckCircle,
  AlertCircle,
  Zap,
  Settings,
} from 'lucide-react'

export default function DesignSystemShowcase() {
  return (
    <div className="min-h-screen bg-gradient-to-br from-corp-white to-corp-pale p-8">
      <div className="max-w-6xl mx-auto space-y-12">
        {/* Header */}
        <div className="space-y-2">
          <h1 className="text-4xl font-bold text-corp-charcoal">
            🎨 PaverBD Design System v2
          </h1>
          <p className="text-xl text-corp-medium">
            Professional Industrial Aesthetic Inspired by Relem
          </p>
        </div>

        {/* Color Palette */}
        <Card title="📊 Paleta de Colores" variant="elevated">
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            {/* Corporativos */}
            <div className="space-y-2">
              <div className="w-full h-24 bg-corp-charcoal rounded-lg shadow-sm border border-corp-pale" />
              <p className="text-sm font-semibold text-corp-dark">Charcoal</p>
              <p className="text-xs text-corp-light">#1a1a1a</p>
            </div>
            <div className="space-y-2">
              <div className="w-full h-24 bg-corp-dark rounded-lg shadow-sm border border-corp-pale" />
              <p className="text-sm font-semibold text-corp-dark">Dark</p>
              <p className="text-xs text-corp-light">#2d2d2d</p>
            </div>
            <div className="space-y-2">
              <div className="w-full h-24 bg-corp-medium rounded-lg shadow-sm border border-corp-pale" />
              <p className="text-sm font-semibold text-corp-dark">Medium</p>
              <p className="text-xs text-corp-light">#4b5563</p>
            </div>
            <div className="space-y-2">
              <div className="w-full h-24 bg-corp-light rounded-lg shadow-sm border border-corp-pale" />
              <p className="text-sm font-semibold text-corp-dark">Light</p>
              <p className="text-xs text-corp-light">#6b7280</p>
            </div>

            {/* Acentos */}
            <div className="space-y-2">
              <div className="w-full h-24 bg-steel-blue rounded-lg shadow-sm border border-corp-pale" />
              <p className="text-sm font-semibold text-corp-dark">Steel Blue</p>
              <p className="text-xs text-corp-light">#3d4f63</p>
            </div>
            <div className="space-y-2">
              <div className="w-full h-24 bg-steel-accent rounded-lg shadow-sm border border-corp-pale" />
              <p className="text-sm font-semibold text-corp-dark">Steel Accent</p>
              <p className="text-xs text-corp-light">#5a6e7a</p>
            </div>

            {/* Funcionales */}
            <div className="space-y-2">
              <div className="w-full h-24 bg-success-muted rounded-lg shadow-sm border border-corp-pale" />
              <p className="text-sm font-semibold text-corp-dark">Success</p>
              <p className="text-xs text-corp-light">#059669</p>
            </div>
            <div className="space-y-2">
              <div className="w-full h-24 bg-warning-muted rounded-lg shadow-sm border border-corp-pale" />
              <p className="text-sm font-semibold text-corp-dark">Warning</p>
              <p className="text-xs text-corp-light">#d97706</p>
            </div>
            <div className="space-y-2">
              <div className="w-full h-24 bg-danger-muted rounded-lg shadow-sm border border-corp-pale" />
              <p className="text-sm font-semibold text-corp-dark">Danger</p>
              <p className="text-xs text-corp-light">#dc2626</p>
            </div>
            <div className="space-y-2">
              <div className="w-full h-24 bg-info-muted rounded-lg shadow-sm border border-corp-pale" />
              <p className="text-sm font-semibold text-corp-dark">Info</p>
              <p className="text-xs text-corp-light">#0891b2</p>
            </div>
          </div>
        </Card>

        {/* Button Variants */}
        <Card title="🎯 Button Variants" variant="elevated">
          <div className="space-y-6">
            <div>
              <h4 className="font-subtitle mb-3">Primary (Acción Principal)</h4>
              <div className="flex flex-wrap gap-3">
                <Button>Guardar</Button>
                <Button loading>Procesando...</Button>
                <Button disabled>Deshabilitado</Button>
                <Button size="xl">Extra Large</Button>
              </div>
            </div>

            <div>
              <h4 className="font-subtitle mb-3">Secondary (Acciones Alternas)</h4>
              <div className="flex flex-wrap gap-3">
                <Button variant="secondary">Cancelar</Button>
                <Button variant="secondary" size="lg">Más Opciones</Button>
                <Button variant="secondary" disabled>Deshabilitado</Button>
              </div>
            </div>

            <div>
              <h4 className="font-subtitle mb-3">Success (Confirmaciones)</h4>
              <div className="flex flex-wrap gap-3">
                <Button variant="success" icon={<CheckCircle size={20} />}>
                  Aceptar
                </Button>
                <Button variant="success">Completado</Button>
              </div>
            </div>

            <div>
              <h4 className="font-subtitle mb-3">Danger (Acciones Críticas)</h4>
              <div className="flex flex-wrap gap-3">
                <Button variant="danger">Eliminar</Button>
                <Button variant="danger" size="lg">Acción Peligrosa</Button>
              </div>
            </div>

            <div>
              <h4 className="font-subtitle mb-3">Warning (Alertas)</h4>
              <div className="flex flex-wrap gap-3">
                <Button variant="warning">Revisar</Button>
                <Button variant="warning" icon={<AlertCircle size={20} />}>
                  Atención
                </Button>
              </div>
            </div>

            <div>
              <h4 className="font-subtitle mb-3">Outline (Navegación)</h4>
              <div className="flex flex-wrap gap-3">
                <Button variant="outline">Detalles</Button>
                <Button variant="outline" icon={<Settings size={20} />}>
                  Configurar
                </Button>
              </div>
            </div>

            <div>
              <h4 className="font-subtitle mb-3">Ghost (Links)</h4>
              <div className="flex flex-wrap gap-3">
                <Button variant="ghost">Ver Más</Button>
                <Button variant="ghost" size="sm">Pequeño</Button>
              </div>
            </div>
          </div>
        </Card>

        {/* Card Variants */}
        <Card title="📦 Card Variants" variant="elevated">
          <div className="grid md:grid-cols-3 gap-6">
            <Card title="Default" subtitle="Sutil, minimalista">
              <p className="text-corp-medium">Uso general, información secundaria</p>
            </Card>

            <Card title="Elevated" subtitle="Con sombra" variant="elevated">
              <p className="text-corp-medium">Información importante, dashboards</p>
            </Card>

            <Card title="Outlined" subtitle="Borde prominente" variant="outlined">
              <p className="text-corp-medium">Formularios, acciones prominentes</p>
            </Card>
          </div>
        </Card>

        {/* Stats Cards */}
        <Card title="📊 Stats Dashboard" variant="elevated">
          <div className="grid md:grid-cols-4 gap-4">
            <Card variant="default">
              <div className="flex items-center gap-3">
                <div className="p-3 bg-steel-blue/10 rounded-lg">
                  <Factory className="text-steel-blue" size={24} />
                </div>
                <div>
                  <p className="text-xs text-corp-light uppercase tracking-wide">
                    En Producción
                  </p>
                  <p className="text-2xl font-bold text-corp-charcoal">42</p>
                </div>
              </div>
            </Card>

            <Card variant="default">
              <div className="flex items-center gap-3">
                <div className="p-3 bg-success-muted/10 rounded-lg">
                  <CheckCircle className="text-success-muted" size={24} />
                </div>
                <div>
                  <p className="text-xs text-corp-light uppercase tracking-wide">
                    Completadas
                  </p>
                  <p className="text-2xl font-bold text-success-muted">38</p>
                </div>
              </div>
            </Card>

            <Card variant="default">
              <div className="flex items-center gap-3">
                <div className="p-3 bg-warning-muted/10 rounded-lg">
                  <AlertCircle className="text-warning-muted" size={24} />
                </div>
                <div>
                  <p className="text-xs text-corp-light uppercase tracking-wide">
                    Pendientes
                  </p>
                  <p className="text-2xl font-bold text-warning-muted">4</p>
                </div>
              </div>
            </Card>

            <Card variant="default">
              <div className="flex items-center gap-3">
                <div className="p-3 bg-danger-muted/10 rounded-lg">
                  <Zap className="text-danger-muted" size={24} />
                </div>
                <div>
                  <p className="text-xs text-corp-light uppercase tracking-wide">
                    Críticas
                  </p>
                  <p className="text-2xl font-bold text-danger-muted">2</p>
                </div>
              </div>
            </Card>
          </div>
        </Card>

        {/* Form Example */}
        <Card title="📝 Ejemplo de Formulario" variant="outlined">
          <form className="space-y-4 max-w-md">
            <Input label="Código del Lote" placeholder="LOT-2026-001" required />
            <Input label="Cantidad Producida" variant="number" min="1" required />
            <Input label="Observaciones" variant="textarea" />

            <div className="flex gap-3 pt-4">
              <Button fullWidth>Guardar Lote</Button>
              <Button variant="secondary" fullWidth>
                Cancelar
              </Button>
            </div>
          </form>
        </Card>

        {/* Typography */}
        <Card title="✍️ Tipografía" variant="elevated">
          <div className="space-y-6">
            <div>
              <h1 className="text-4xl font-bold text-corp-charcoal">
                H1 - Heading Principal
              </h1>
              <p className="text-sm text-corp-light mt-2">2rem, font-bold</p>
            </div>

            <div>
              <h2 className="text-3xl font-semibold text-corp-charcoal">
                H2 - Heading Secundario
              </h2>
              <p className="text-sm text-corp-light mt-2">1.75rem, font-semibold</p>
            </div>

            <div>
              <h3 className="text-2xl font-semibold text-corp-charcoal">
                H3 - Subheading
              </h3>
              <p className="text-sm text-corp-light mt-2">1.375rem, font-semibold</p>
            </div>

            <div>
              <p className="text-base text-corp-dark">
                Body Text - Texto regular para párrafos y contenido principal
              </p>
              <p className="text-sm text-corp-light mt-2">1rem, regular</p>
            </div>

            <div>
              <p className="text-sm text-corp-light">
                Small Text - Texto pequeño para ayuda y subtítulos
              </p>
              <p className="text-xs text-corp-light mt-2">0.875rem, regular</p>
            </div>
          </div>
        </Card>

        {/* Spacing & Layout */}
        <Card title="📐 Espaciado & Layout" variant="elevated">
          <div className="space-y-4">
            <div className="space-y-3">
              <p className="font-semibold text-corp-dark">Grid Responsive</p>
              <div className="grid md:grid-cols-3 gap-4">
                <div className="bg-steel-blue/10 p-4 rounded-lg text-center text-sm font-medium text-steel-blue">
                  Col 1
                </div>
                <div className="bg-steel-blue/10 p-4 rounded-lg text-center text-sm font-medium text-steel-blue">
                  Col 2
                </div>
                <div className="bg-steel-blue/10 p-4 rounded-lg text-center text-sm font-medium text-steel-blue">
                  Col 3
                </div>
              </div>
            </div>

            <div className="space-y-3">
              <p className="font-semibold text-corp-dark">Espaciado Vertical</p>
              <div className="space-y-2">
                <div className="bg-success-muted/10 p-2 rounded text-sm">
                  space-y-2
                </div>
                <div className="bg-success-muted/10 p-2 rounded text-sm">
                  (8px entre elementos)
                </div>
              </div>
            </div>

            <div className="space-y-3">
              <p className="font-semibold text-corp-dark">Container Professional</p>
              <div className="container-professional">
                <p className="text-corp-medium">bg-white | rounded-lg | border | p-6</p>
              </div>
            </div>
          </div>
        </Card>

        {/* Badges */}
        <Card title="🏷️ Badges" variant="elevated">
          <div className="space-y-4">
            <div className="flex flex-wrap gap-2">
              <span className="badge-primary">Primary Badge</span>
              <span className="badge-success">Success Badge</span>
              <span className="badge-warning">Warning Badge</span>
              <span className="badge-danger">Danger Badge</span>
            </div>

            <div className="text-sm text-corp-light">
              px-3 py-1.5 | rounded-full | text-xs | font-semibold
            </div>
          </div>
        </Card>

        {/* Footer */}
        <div className="text-center py-8 border-t border-corp-pale space-y-2">
          <p className="text-corp-medium">
            🎨 Design System v2 Professional Industrial
          </p>
          <p className="text-sm text-corp-light">
            Inspirado en Relem.com - Especialización en Calidad Industrial
          </p>
        </div>
      </div>
    </div>
  )
}
