import { useState } from 'react'
import { Image } from 'lucide-react'

/**
 * Thumbnail con fallback a icono Lucide cuando la imagen falla.
 * Reemplaza el patrón innerHTML inline previo (SEC: evita XSS-via-innerHTML).
 */
export function ProductThumb({ src, alt }: { src: string; alt: string }) {
  const [errored, setErrored] = useState(!src)

  if (errored || !src) {
    return <Image size={24} className="text-gray-300" />
  }

  return (
    <img
      src={src}
      alt={alt}
      className="w-full h-full object-cover"
      onError={() => setErrored(true)}
    />
  )
}

export default ProductThumb
