import { Routes } from '@angular/router';

import { Filiais } from './filiais/filiais';
import { Inicio } from './inicio/inicio';

export const routes: Routes = [
  { path: '', component: Inicio },
  // O FWCallApp abre o app por index.html: a rota precisa existir (TDN).
  { path: 'index.html', component: Inicio },
  { path: 'filiais', component: Filiais },
  { path: '**', redirectTo: '' },
];
