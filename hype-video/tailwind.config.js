/** @type {import('tailwindcss').Config} */
module.exports = {
  content: ["./src/**/*.{js,ts,jsx,tsx}"],
  theme: {
    extend: {
      colors: {
        "hitone-green": "rgb(51, 242, 128)",
        "hitone-red": "rgb(255, 89, 89)",
        "hitone-asset": "rgb(255, 115, 102)",
        "hitone-leverage": "rgb(255, 191, 77)",
        "hitone-side": "rgb(102, 217, 255)",
      },
    },
  },
  plugins: [],
};
