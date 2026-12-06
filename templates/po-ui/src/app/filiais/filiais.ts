import { Component, DestroyRef, OnInit, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { PoPageModule, PoTableColumn, PoTableModule } from '@po-ui/ng-components';
import { ProBranch, ProBranchService } from '@totvs/protheus-lib-core';

@Component({
  selector: 'app-filiais',
  imports: [PoPageModule, PoTableModule],
  templateUrl: './filiais.html',
})
export class Filiais implements OnInit {
  private readonly filiais = inject(ProBranchService);
  private readonly destroyRef = inject(DestroyRef);

  readonly colunas: PoTableColumn[] = [
    { property: 'Code', label: 'Filial' },
    { property: 'Description', label: 'Descrição' },
    { property: 'CompanyCode', label: 'Empresa' },
    { property: 'City', label: 'Cidade' },
    { property: 'State', label: 'UF' },
  ];
  readonly itens = signal<ProBranch[]>([]);
  readonly carregando = signal(true);
  readonly erro = signal('');

  ngOnInit(): void {
    // Requisição HTTP para /api/framework/environment/v1/branches: o protheus-lib-core
    // anexa o token e o endereço do REST quando o app roda dentro do Protheus.
    this.filiais
      .getUserBranches()
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (lista) => {
          this.itens.set(lista.items ?? []);
          this.carregando.set(false);
        },
        error: (falha: unknown) => {
          const detalhe = falha instanceof Error ? falha.message : 'erro desconhecido';
          this.erro.set(`Não foi possível carregar as filiais (${detalhe}).`);
          this.carregando.set(false);
        },
      });
  }
}
