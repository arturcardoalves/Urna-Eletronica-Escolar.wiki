
/*
  TECLADO DA URNA ELETRONICA
  Arduino Pro Micro ATmega32U4
  13 teclas - USB HID

  Numeros: 0 a 9
  Branco: B
  Corrige: Delete
  Confirma: Enter
*/

#include <Keyboard.h>

const byte TOTAL_TECLAS = 13;

// Pinos conectados aos switches
const byte pinos[TOTAL_TECLAS] = {
  3, 4, 5, 6,
  7, 8, 9, 10,
  16, 14, 15, A0, A1
};

// Teclas enviadas ao computador
const byte teclas[TOTAL_TECLAS] = {
  '1', '2', '3', 'b',
  '4', '5', '6', KEY_DELETE,
  '7', '8', '9', KEY_RETURN,
  '0'
};

// Controle de debounce
bool leituraAnterior[TOTAL_TECLAS];
bool estadoEstavel[TOTAL_TECLAS];

unsigned long ultimaMudanca[TOTAL_TECLAS];

const unsigned long debounceMs = 30;

void setup() {

  // Configura todos os botoes
  for (byte i = 0; i < TOTAL_TECLAS; i++) {

    pinMode(pinos[i], INPUT_PULLUP);

    leituraAnterior[i] = HIGH;
    estadoEstavel[i] = HIGH;
    ultimaMudanca[i] = 0;
  }

  // Inicia teclado USB
  Keyboard.begin();
}

void loop() {

  for (byte i = 0; i < TOTAL_TECLAS; i++) {

    bool leitura = digitalRead(pinos[i]);

    // Detecta mudanca fisica
    if (leitura != leituraAnterior[i]) {
      ultimaMudanca[i] = millis();
    }

    // Aguarda estabilizacao
    if (millis() - ultimaMudanca[i] >= debounceMs) {

      if (leitura != estadoEstavel[i]) {

        estadoEstavel[i] = leitura;

        // Botao pressionado
        if (estadoEstavel[i] == LOW) {
          Keyboard.press(teclas[i]);
        }

        // Botao solto
        else {
          Keyboard.release(teclas[i]);
        }
      }
    }

    leituraAnterior[i] = leitura;
  }
}
