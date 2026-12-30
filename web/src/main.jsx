import '@fontsource-variable/manrope';
import './styles.css';
import './capture.js';
import { createRoot } from 'react-dom/client';
import App from './App.jsx';
import { soft } from './soft.js';

createRoot(document.getElementById('root')).render(<App />);
soft();
