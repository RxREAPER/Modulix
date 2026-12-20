/** @type {import('tailwindcss').Config} */
export default {
  content: [
    "./index.html",
    "./src/**/*.{js,ts,jsx,tsx}",
  ],
  darkMode: ['class', '[data-theme="midnight"]'],
  theme: {
    extend: {
      fontFamily: {
        serif: ['"EB Garamond"', 'Georgia', 'serif'],
        sans: ['"IBM Plex Sans"', 'system-ui', '-apple-system', 'sans-serif'],
        mono: ['"IBM Plex Mono"', 'ui-monospace', 'SFMono-Regular', 'monospace'],
      },
      colors: {
        scaffold: {
          light: '#F7F4EE',
          dark: '#0B0D14',
        },
        card: {
          light: '#FDFBF7',
          dark: '#11141C',
        },
        surface: {
          light: '#EFE9DF',
          dark: '#1A1E28',
        },
        border: {
          light: 'rgba(31, 27, 22, 0.08)',
          dark: 'rgba(238, 240, 245, 0.08)',
        },
        ink: {
          light: '#1F1B16',
          dark: '#EEF0F5',
        },
        muted: {
          light: '#6E655A',
          dark: '#8890A4',
        },
        accent: {
          DEFAULT: '#1D4ED8',
          dark: '#3B82F6',
          subtle: '#EAEFF8',
          subtleDark: '#162238',
        },
      },
      boxShadow: {
        sketch: '0 1px 2px rgba(31, 27, 22, 0.05)',
        sketchDark: 'none',
      },
    },
  },
  plugins: [],
}
