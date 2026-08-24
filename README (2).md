# Operações de Exportação do Porto de Santos (SQL)

Projeto de modelagem de banco relacional e análise em SQL, feito como exercício de portfólio. Simula as operações de exportação do Porto de Santos e evolui de consultas simples até window functions, CTE encadeada e uma view.

## Sobre os dados

O banco é populado com dados sintéticos, gerados diretamente em SQL (não é um dataset baixado pronto). Cobre 8 exportadoras dos principais setores que passam pelo Porto de Santos (grãos, açúcar, celulose, carne, café, suco de laranja, algodão), 7 navios, 8 portos de destino reais, 522 dias úteis de cotação do dólar ao longo de 2023 e 2024, e 400 cargas embarcadas nesse período.

Banco de dados: PostgreSQL, hospedado no Supabase.

## Modelo do banco

Cinco tabelas: exportadoras, navios e portos_destino como tabelas de referência, cambio com a cotação diária do dólar, e cargas como tabela principal, conectando as outras quatro por chave estrangeira. Toda tabela tem chave primária autoincrementada e restrições CHECK impedindo valor negativo em peso e capacidade.

## O que o projeto cobre

- Modelagem do banco do zero, com chave primária, chave estrangeira e restrições de integridade
- Geração de dados sintéticos direto em SQL, incluindo uma correção de um bug real do Postgres (ORDER BY random() LIMIT 1 dentro de subconsulta não correlacionada não randomiza por linha)
- Consultas de agregação simples (volume por mês)
- JOIN entre tabelas (volume por exportadora)
- Window functions: RANK para ranking, LAG para variação percentual mês a mês, média móvel de 3 meses
- CTE encadeada cruzando volume exportado com a cotação do câmbio
- Uma view (vw_cargas_detalhado) resumindo os dados prontos pra consulta

## Principais achados

- Cítrico Sul Sucos e Bandeirantes Grãos lideram em volume total exportado entre as 8 exportadoras simuladas.
- Coreia do Sul, Países Baixos e China são os destinos de maior volume entre os 8 portos simulados.
- O volume mensal exportado varia consideravelmente mês a mês, o que motivou o uso de média móvel de 3 meses pra enxergar a tendência de fundo sem o ruído de cada mês isolado.

## Tecnologias

PostgreSQL, Supabase

## Estrutura do repositório

```
porto_santos_completo.sql   schema completo, dados e todas as consultas, comentado e testado do zero
```

## Como rodar

Cria um projeto gratuito em [supabase.com](https://supabase.com), abre o SQL Editor e cola o conteúdo do arquivo em blocos (tabela por tabela, depois os dados, depois as consultas). Não recomendado colar o arquivo inteiro de uma vez, editores de SQL no navegador podem cortar textos muito longos no meio do colar.
