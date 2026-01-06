import { createGlobalStyle } from 'styled-components';
import { theme } from './theme';

export const GlobalStyles = createGlobalStyle`
  * {
    margin: 0;
    padding: 0;
    box-sizing: border-box;
  }

  html {
    font-size: 16px;
    scroll-behavior: smooth;
  }

  html, body, #root {
    height: 100%;
    width: 100%;
  }

  body {
    font-family: ${theme.fonts.primary};
    background-color: ${theme.colors.background};
    color: ${theme.colors.textPrimary};
    -webkit-font-smoothing: antialiased;
    -moz-osx-font-smoothing: grayscale;
    overflow-x: hidden;
    line-height: 1.5;
    letter-spacing: -0.01em;
  }

  /* Better text rendering on desktop */
  h1, h2, h3, h4, h5, h6 {
    text-rendering: optimizeLegibility;
    font-feature-settings: 'kern' 1;
  }

  /* Custom scrollbar for webkit browsers - refined for desktop */
  ::-webkit-scrollbar {
    width: 10px;
    height: 10px;
  }

  ::-webkit-scrollbar-track {
    background: rgba(255, 255, 255, 0.03);
    border-radius: 5px;
  }

  ::-webkit-scrollbar-thumb {
    background: rgba(255, 255, 255, 0.15);
    border-radius: 5px;
    border: 2px solid transparent;
    background-clip: padding-box;
  }

  ::-webkit-scrollbar-thumb:hover {
    background: rgba(255, 255, 255, 0.25);
  }

  ::-webkit-scrollbar-corner {
    background: transparent;
  }

  /* Firefox scrollbar */
  * {
    scrollbar-width: thin;
    scrollbar-color: rgba(255, 255, 255, 0.15) transparent;
  }

  /* Selection color */
  ::selection {
    background: ${theme.colors.accentGreen}40;
    color: ${theme.colors.textPrimary};
  }

  /* Button reset */
  button {
    border: none;
    background: none;
    cursor: pointer;
    font-family: inherit;
    color: inherit;
    font-size: inherit;
  }

  button:disabled {
    cursor: not-allowed;
  }

  /* Input reset */
  input {
    border: none;
    outline: none;
    font-family: inherit;
    background: transparent;
    color: inherit;
  }

  /* Link reset */
  a {
    color: inherit;
    text-decoration: none;
  }

  /* Prevent text selection on interactive elements */
  button, [role="button"] {
    user-select: none;
    -webkit-user-select: none;
  }

  /* Better focus states for desktop */
  *:focus-visible {
    outline: 2px solid ${theme.colors.accentGreen};
    outline-offset: 2px;
    border-radius: 4px;
  }

  /* Remove focus outline for mouse users */
  *:focus:not(:focus-visible) {
    outline: none;
  }

  /* Number input without spinners */
  input[type="number"]::-webkit-inner-spin-button,
  input[type="number"]::-webkit-outer-spin-button {
    -webkit-appearance: none;
    margin: 0;
  }
  input[type="number"] {
    -moz-appearance: textfield;
  }

  /* Smooth transitions for theme changes */
  * {
    transition-property: background-color, border-color, color, fill, stroke;
    transition-timing-function: ease;
    transition-duration: 0s;
  }

  /* Desktop typography scales */
  @media (min-width: ${theme.breakpoints.lg}) {
    html {
      font-size: 16px;
    }
  }

  @media (min-width: ${theme.breakpoints.xl}) {
    html {
      font-size: 17px;
    }
  }

  @media (min-width: ${theme.breakpoints['2xl']}) {
    html {
      font-size: 18px;
    }
  }

  /* Prevent layout shift from scrollbars */
  html {
    overflow-y: scroll;
  }

  /* Glass card utility class */
  .glass-card {
    background: rgba(0, 0, 0, 0.4);
    backdrop-filter: blur(20px);
    -webkit-backdrop-filter: blur(20px);
    border: 1px solid rgba(255, 255, 255, 0.1);
    box-shadow: 
      0 4px 30px rgba(0, 0, 0, 0.3),
      inset 0 1px 0 rgba(255, 255, 255, 0.1);
  }
`;
