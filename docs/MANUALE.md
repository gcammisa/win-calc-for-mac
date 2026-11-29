# Calcolatrice per Mac · Manuale d’uso

Se usavi la Calcolatrice di Windows, qui ritrovi la disposizione dei tasti, le modalità e il comportamento dei calcoli in un’app nativa per macOS. Il progetto riutilizza il motore open source di Microsoft per le modalità Standard, Scientifica e Programmatore. La finestra, i grafici, i convertitori e l’integrazione con la tastiera e gli appunti sono stati realizzati per Mac. È un progetto indipendente.

## Primo avvio

Se hai già `Calculator.app`, trascinala nella cartella Applicazioni e aprila dal Finder. Se parti dai sorgenti, servono macOS 14 o successivo e Xcode con gli strumenti da riga di comando. Nel Terminale esegui questi comandi.

```sh
git clone https://github.com/gcammisa/win-calc-for-mac.git
cd win-calc-for-mac
./scripts/build-app.sh release --universal
open build/Calculator.app
```

Il comando crea un’app per Apple silicon e Intel. La build locale usa una firma ad hoc. La procedura per firmare e autenticare una copia da distribuire è nella [guida al rilascio](RELEASE.md).

## Scegliere come calcolare

Apri il menu **☰** in alto a sinistra e fai clic sulla riga della modalità che vuoi usare. Puoi anche passare da una modalità all’altra dalla barra dei menu del Mac.

| Modalità | Quando usarla | Prova |
| --- | --- | --- |
| Standard · ⌘1 | Conti di tutti i giorni, sconti e percentuali. Esegue le operazioni nell’ordine di inserimento. | Digita `2 + 3 × 4 =`. Ottieni **20**. |
| Scientifica · ⌘2 | Espressioni con precedenze e parentesi, potenze, logaritmi e trigonometria. Il tasto **2nd** mostra le funzioni alternative. | Con gli stessi tasti ottieni **14**. Per il seno di 30°, scegli **DEG**, inserisci `30` e premi **sin**. |
| Programmatore · ⌘3 | Valori binari, ottali, decimali ed esadecimali, operazioni sui bit e scelta della lunghezza della parola. | Seleziona **DEC**, digita `255` e leggi **FF** sulla riga **HEX**. Apri la vista dei bit per cambiarne uno con un clic. |
| Grafici · ⌘4 | Disegnare funzioni, curve implicite e regioni definite da disuguaglianze. | Inserisci `y = x^2` e premi Invio per disegnare una parabola. |
| Calcolo della data · ⌘5 | Misurare un intervallo di calendario oppure aggiungere o sottrarre anni, mesi e giorni. | Scegli la differenza tra date e imposta il 28 febbraio e il 1º marzo 2024. Il totale è **2 giorni**. |

## Ritrovare e riutilizzare un risultato

Fai clic sull’**orologio** o premi **⌘Y**. Quando c’è spazio, la finestra si allarga verso destra per accogliere il pannello e il tastierino conserva la sua larghezza. A schermo intero o vicino ai limiti dello schermo, il pannello appare in sovrapposizione. Premi di nuovo ⌘Y per chiuderlo.

- **Cronologia.** In Standard e Scientifica, seleziona un calcolo precedente per riprenderlo. Il menu contestuale della voce permette di copiarne il risultato o eliminarla. Il pulsante di esportazione salva la cronologia. Le due modalità visualizzano le rispettive operazioni.
- **Memoria.** Premi **MS** per conservare il numero sul display, **MR** per richiamarlo, **M+** o **M−** per aggiungere o sottrarre il valore corrente alla memoria. Se conservi più numeri, apri la scheda **Memoria** e scegli la voce su cui agire. **MC** svuota la memoria.

## Convertire unità e valute

Nel menu ☰ scegli la grandezza, per esempio **Lunghezza**. Seleziona le unità di partenza e di arrivo, poi inserisci il valore. Per convertire nella direzione opposta usa il comando di scambio. Per esempio, **1 pollice** corrisponde a **2,54 centimetri**.

In **Valuta** scegli due valute e controlla la **data del cambio**. Puoi scegliere Frankfurter o la Banca centrale europea. Il primo aggiornamento richiede una connessione. Dopo un aggiornamento riuscito, l’app conserva i tassi sul Mac e permette di usarli anche senza rete. La data indica a quando risalgono i dati utilizzati.

## Esplorare un grafico

1. In **Grafici** inserisci `y = a*x^2` e premi Invio. Apri **Parametri** e sposta il cursore di `a` per vedere come cambia la parabola.
2. Aggiungi `x^2 + y^2 = 4` per disegnare un cerchio sullo stesso piano. Puoi inserire fino a 14 equazioni. L’icona dell’occhio nasconde temporaneamente una curva e il menu del colore permette di cambiarne l’aspetto.
3. Trascina il grafico per spostarti e usa il gesto di zoom sul trackpad o i pulsanti **+** e **−**. Per studiare una funzione, apri l’analisi dal menu dell’equazione. I risultati numerici, come zeri ed estremi, dipendono dall’intervallo esaminato.
4. Per condividere il disegno, fai clic con il tasto destro sul grafico e scegli il comando per copiarlo o salvarlo in PNG. Per lavorare sui numeri di una funzione `y = f(x)`, apri la tabella dei valori e scegli l’esportazione CSV.

## Tastiera e preferenze del Mac

| Azione | Tasti |
| --- | --- |
| Calcolare il risultato | Invio oppure = |
| Cancellare l’ultima cifra / azzerare il calcolo | ⌫ / Esc |
| Copiare il risultato / incollare un numero | ⌘C / ⌘V |
| Annullare / ripetere una modifica | ⌘Z / ⇧⌘Z |
| Tenere la finestra in primo piano | ⌥⌘T |
| Aprire l’elenco delle scorciatoie | ⌘/ |

Sul tastierino usa `*` per moltiplicare e `/` per dividere. Puoi incollare un singolo numero sul display, anche in notazione esponenziale. Nei campi dei grafici puoi incollare un’intera equazione.

Apri **Impostazioni** con **⌘,** per scegliere italiano o inglese, aspetto chiaro o scuro e se ripristinare l’ultimo calcolo e la memoria all’avvio. Il formato di numeri e date segue la regione configurata in macOS. Calcoli, cronologia e impostazioni dei grafici restano sul Mac. L’aggiornamento dei cambi contatta il fornitore selezionato.
