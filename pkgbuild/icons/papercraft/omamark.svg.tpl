<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Omamark</title>
  <desc>Omamark' logo in the theme's colors: a gauge, pale on a tile of the main color, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <!-- Omarchy draws this template in the theme's colors (omarchy-theme-set-icons). -->
  <g transform="translate(64 64) scale(3)">
    <!-- The tile, with one hard shadow as Omarchy's own icons have. -->
    <rect x="4" y="4" width="120" height="120" rx="26" fill="{{ icon_shadow }}" transform="translate(0 3)"/>
    <rect x="4" y="4" width="120" height="120" rx="26" fill="url(#main)"/>
    <!-- A gauge with its needle high. -->
    <g transform="translate(0 2)">
      <path d="M28 88 A40 40 0 1 1 100 88" fill="none" stroke="{{ icon_paper }}" stroke-width="13" stroke-linecap="round"/>
      <path d="M64 74 L86 48" fill="none" stroke="{{ icon_paper }}" stroke-width="10" stroke-linecap="round"/>
      <circle cx="64" cy="74" r="10" fill="{{ icon_paper }}"/>
    </g>
  </g>
</svg>
