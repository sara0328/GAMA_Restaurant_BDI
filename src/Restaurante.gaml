model Restaurante_sin_grid


global {
	
  // Número de camareros y clientes 
  // En la memoria lo cambiaremos para ver distintos casos: 
  // 1. más camareros que clientes
  // 2. mismo numero de camareros y clientes
  // 3. camareros insuficientes
  
  
  int n_clientes  <- 2;
  int n_camareros <- 2;
  
 // Roles:
	string Cliente_role <- "Cliente";
	string Camarero_role <- "Camarero";
  
//  Acciones que se usaran en el contenido de los mensajes (estos son los que se veían en el documento de diseño)
	string asignar_camarero <- "Asignar_camarero";
	string solicitar_pedido <- "Solicitar_pedido";  
  	
// Predicados que se usan en el contenido de los mensajes (estos son los que se veían en el documento de diseño)
	string camarero_asignado <- "Camarero_asignado";
	string pedido_solicitado <- "Pedido_solicitado";

  // Crearemos tantos agentes como hayamos definido anteriormente 
  init {
    create df number: 1; // creamos un directorio para que los agentes se puedan encontrar
    create camarero number: n_camareros; // crearemos los camareros en el directorio 
    create cliente number: n_clientes; // crearemos los clientes, que entraran al restaurante segun empieza la simulación
  }
}


// Facilitador de directorio: permite a los agentes conocerse por primera vez a partir de los roles con los que se registran
species df {
  list<pair> yellow_pages <- []; 
  // Para registrar un agente segun su rol
  bool register(string the_role, agent the_agent) {
  	add the_role::the_agent to: yellow_pages;
  	return true;
  }
  // Para buscar agentes segun su rol
  list search(string the_role) {
  	list<agent> found_ones <- [];
	loop i from:0 to: (length(yellow_pages)-1) {
		pair candidate <- yellow_pages at i;
		if (candidate.key = the_role) {
			add item:candidate.value to: found_ones; }
		} 
	return found_ones;	
	} 
}


// Definición del agente Camarero
species camarero skills: [fipa] control: simple_bdi {
	// Atributos del camarero (creencias internas)
    string estado <- "libre";        // representa sus creencias. Al inicializarse el camarero tiene disponibilidad total (esta libre)
    int camarero_id;				 // ID del camarero (esto sirve también para que el cliente ubique a su camarero y sepa cual acepta y cual rechaza)
    agent cliente_en_CFP <- nil;     // guarda el cliente al que se propuso en el cfp (es una referencia al agente al que vamos a ser asignados)

    init {
        ask first(df) { do register(Camarero_role, myself); } // Cuando se crea el camarero se registra en el Directorio de Agentes (DF)
        camarero_id <- int(index); // Cada camarero tendra un indice distinto
    }

    // PROTOCOLO 1 : ASIGNACIÓN DE CAMARERO (CFP)
    // Responder CFP:
    // Este reflex se activa cuando el camarero está libre y detecta que hay mensajes de CFP pendientes en su cola de entrada.
    reflex responder_a_clientes when: estado = "libre" and length(cfps) > 0 {
    	// El camarero asume que no ha encontrado ningún CFP válido (inicializamos con nil)
        message m <- nil; 
        
        // Itera sobre todos los mensajes en la cola 'cfps' para buscar el mensaje
        loop msg over: cfps {
            list L <- list(msg.contents);// Extrae el contenido del mensaje
            
            // Verifica que el contenido sea el esperado [asignar_camarero], para diferenciando de otros CFPs (en este caso no hay pero es buena práctica)
            if (length(L) > 0 and string(L at 0) = asignar_camarero) {
                m <- msg; // Si es el CFP correcto, guarda la referencia del mensaje
                break;  // Sale del bucle para procesar el primer CFP encontrado
            }
        }
        // Intención: Si se ha aencontrado un CFP válido, el camarero procede a proponer
        if (m != nil) {
        	// Envía la propuesta (PROPOSE) con su ID para que el cliente pueda identificarlo
            do propose message: m contents: [camarero_id];
            write "PROPOSE (Camarero): Camarero " + camarero_id + " se propuso al cliente " + string(m.sender) + ".";
            
            // Actualización de Creencia: Pasa a esperar el resultado del CFP
        	// Ahora está esperando y ya no está 'libre'.
            estado <- "esperando_resultado_cfp";
            // (Creencia) guardará la referencia al cliente para el que se propuso
	        // Esto permite al camarero validar si un ACCEPT o REJECT posterior es relevante para su última propuesta
            cliente_en_CFP <- m.sender;
        }
    }

    // Confirmación de asignación:
    // Este reflex se activa cuando el cliente que ha hecho el cfp toma una decisión y envia un mensaje de ACCEPT_PROPOSAL
    reflex confirmar_asignacion when: !empty(accept_proposals) {
        
        message m <- first(accept_proposals); // Coge el primer mensaje de la cola 'accept_proposals'
        agent cliente_ref <- m.sender; // Coge la referencia al agente que envió la aceptación

        // Solo confirmar si viene del cliente al que se propuso
        if (cliente_ref = cliente_en_CFP) {
        	// el camarero confirma la aceptación enviando un INFORM al cliente. Este INFORM es la señal final la asignación (intencion)
            do inform message: m contents: ["Camarero_asignado", camarero_id];
            
            estado <- "asignado"; // Actualizamos la creencia: El camarero pasa al estado 'asignado' (ya no esta libre para nuevos CFPs y puede recibir pedidos)
            write "INFORM (Camarero): Camarero " + camarero_id + " ha sido asignado al cliente " + string(cliente_ref);
            cliente_en_CFP <- nil;  // Se resetea la referencia del cliente en CFP
        }
        // Esto garantiza que el mensaje no se dispare de nuevo si el estado cambia
    	remove m from: accept_proposals;
    }

    // Procesar REJECT 
    // Este reflex se activa cada vez que el camarero tiene mensajes REJECT_PROPOSAL pendientes
	// Va a cambiar el estado si el rechazo es relevante y va a limpiar la cola
    reflex procesar_rejects when: length(reject_proposals) > 0 {

        // iterar copia de la lista para evitar modificar mientras se recorre
        list<message> lista_rejects <- copy(reject_proposals);

		// Recorre todos los mensajes de rechazo que llegaron al camarero. Lo hace cuando:
		// 1. El camarero está activamente esperando un resultado (estado = "esperando_resultado_cfp")
        // 2. El rechazo proviene del cliente al que el camarero propuso (r.sender = cliente_en_CFP)
        loop r over: lista_rejects {

            // Solo procesar REJECT del cliente en CFP
            if (estado = "esperando_resultado_cfp" and r.sender = cliente_en_CFP) {
                write "Camarero " + camarero_id + " recibió REJECT de " + string(r.sender) ;
                write "Camarero " + camarero_id + " vuelve a libre después del REJECT";
                estado <- "libre"; // Actualización de Creencia: Vuelve a estar disponible
                cliente_en_CFP <- nil; // reset
            }

            // Eliminamos el mensaje.Esto es lo que evita que el mensaje de REJECT de un cliente reaparezca y dispare el reflex de nuevo en el siguiente CFP.
            remove r from: reject_proposals;
        }
    }
	// PROTOCOLO 2: SOLICITUD DE PEDIDO
    // Este reflex se activa cuando el camarero tiene mensajes REQUEST pendientes en su cola.
	// Es el inicio del protocolo Request para la toma del pedido.
    reflex recibir_request_pedido when: length(requests) > 0 {
        message req <- first(requests); // Coge el primer mensaje de la cola 'requests' (el pedido)
        list contenido <- list(req.contents); // Extrae el contenido del pedido

		// El camarero toma una decisión basada en su creencia interna que es el 'estado'
        if (estado != "asignado") {
        	// Hacemos REFUSE cuando el camarero no puede atender el pedido porque no está asignado
            do refuse message: req contents: ["No disponible"];
            write "REFUSE (Camarero): Camarero " + camarero_id + " rechazó pedido (ocupado)";
        } else {
        	// Hacemos AGREE cuando el camarero está asignado al cliente y puede procesar la solicitud
            do agree message: req contents: ["Pedido aceptado"];
            write "AGREE (Camarero): Camarero " + camarero_id + " aceptó tomar pedido";
			
			// Una vez que el camarero acepta, simula la acción interna de registrar el pedido
        	// Responde con un INFORM para notificar al cliente que la acción se ha completado
            do inform message: req contents: ["Pedido_registrado"];
            write "INFORM (Camarero): Camarero" + camarero_id + " informa al cliente del pedido registrado";
        }
        // Esto asegura que la solicitud no se dispare de nuevo en el siguiente tick.
    	remove req from: requests;
    }
}



// Definición del agente Cliente
species cliente skills:[fipa] control: simple_bdi{

    string estado <- "buscando_camarero"; // representa la creencia interna del cliente
    agent mi_camarero <- nil; // Referencia al camarero que el cliente espera o ha sido asignado
    int cliente_id; // ID del cliente
	string pedido <- "Hamburguesa"; // Creencia sobre el pedido que desea ordenar
	
    init {
         cliente_id <- int(self.index); // Inicializa el ID usando el índice de creación del agente
        write "Cliente " + cliente_id + " ha llegado al restaurante.";
        
        // El cliente se registra en el DF (Directorio de Agentes) por si otros agentes (como el camarero) necesitan contactarlo (aunque en este caso es el iniciador)
        ask first(df) { do register(Cliente_role, self); }

        // Se añade un deseo al agente. Esto dispara el Plan BDI y es lo que inicia el CFP para asignar camarero
        do add_desire(new_predicate("buscar_camarero"));
    }
	// PROTOCOLO 1 : ASIGNACIÓN DE CAMARERO (CFP)
	// PLAN: buscar camarero (envía el CFP)
	// Este plan se ejecuta cuando la intención "buscar_camarero" es activa
	plan enviar_CFP intention: new_predicate("buscar_camarero") {
	
	  // Consulta el Directorio de Agentes (DF) para encontrar todos los agentes registrados con el rol 'Camarero_role'
	  list<agent> camareros_disp;
	  ask first(df) { camareros_disp <- search(Camarero_role); }
	
	  if (empty(camareros_disp)) {
	  	// Si no hay camareros disponibles se frustra el deseo
	    write "Cliente " + cliente_id + ": no hay camareros disponibles.";
	    do remove_desire(new_predicate("buscar_camarero"));
	    return;
	  }
	
	  // Envia el CFP 
	  do start_conversation
	     to: camareros_disp // Envía a la lista completa de agentes encontrados
	     protocol: 'fipa-contract-net'
	     performative: 'cfp'
	     contents: [asignar_camarero]; // Envía a la lista completa de agentes encontrados
	
	  write "CFP (Cliente): Cliente " + cliente_id + " ha enviado CFP a " + length(camareros_disp) + " camareros";
	  
	  //Actualización de Creencia: El cliente ahora espera respuestas PROPOSE
	  estado <- "esperando_propuestas";
	
	  // Evitamos que el CFP se envíe repetidamente en ticks posteriores
	  do remove_desire(new_predicate("buscar_camarero"));
	}
    
    // Respuesta al propose (evaluar y elegir al camarero)
    // Se activa cuando el cliente ha enviado un CFP (estado = "esperando_propuestas") y ha recibido al menos una propuesta PROPOSE.
	reflex evaluar_y_elegir when: estado = "esperando_propuestas" and length(proposes) > 0 {
	    
	    list<message> props <- proposes; // Lista de propuestas 
	    message primera <- props at 0; // Elige la primera 
	
	    // Sacamos la info de la primera propuesta 
	    list contenido <- list(primera.contents);
	    int cid <- int(contenido at 0);
	
	    // Aceptamos esa primera propuesta y se comunica al camaprero
	    do accept_proposal message: primera contents: primera.contents;
	
	    // Rechazaremos y eliminaremos el resto de propuestas
	    loop msg over: props {
	        if (msg != primera) {
	            do reject_proposal message: msg contents: msg.contents;
	        }
	        // Importante: forzamos el drenaje de la lista de propuestas del cliente
	        remove msg from: proposes; 
	    }
	
	    // Actualizamos las creencias del cliente que se va a quedar esperando hasta que el camarero le mande el inform
	    mi_camarero <- primera.sender;
	    estado <- "esperando_inform_camarero";
	    
	    write "ACCEPT PROPOSAL (Cliente): Cliente " + cliente_id + " aceptó camarero id " + cid + ". Esperando confirmación (INFORM).";
	}
	
	// Se activa cuando el cliente está esperando la confirmación (INFORM) de su camarero.
	reflex recibir_confirmacion_camarero when: estado = "esperando_inform_camarero" and length(informs) > 0 {
	    message m <- first(informs);
        list contenido <- list(m.contents);
        
        // Verificamos que el INFORM sea la confirmación de asignación finalizada.
        if (string(contenido at 0) = camarero_asignado) {
            write "Cliente " + cliente_id + ": Ha recibido el INFORM del camarero. Procede a solicitar pedido.";
            // Cuando recibe el inform, su creencia cambia y pasa a tener un camarero asignado
            estado <- "camarero_asignado"; 
        }
	}
	// Si ya tengo camarero elegido, cualquier PROPOSE que llegue se rechaza de inmediato
	reflex rechazar_propuestas_tardias when: (estado = "esperando_inform_camarero" or estado = "camarero_confirmado") and length(proposes) > 0 {
	  loop msg over: proposes {
	    do reject_proposal message: msg contents: msg.contents; //rechaza el propose 
	  }
	}
	
	// PROTOCOLO 2 : SOLICITUD DE PEDIDO
	// Este reflex se activa cuanto el cliente confirma que tiene un camarero asignado
	reflex enviar_solicitud_pedido when: estado = "camarero_asignado" {
	    // Usamos start_conversation con request para solicitar el pedido al camarero 	
	    do start_conversation 
	        to: [mi_camarero] 
	        protocol: 'fipa-request' 
	        performative: 'request'  // Hacemos el request
	        contents: [solicitar_pedido, pedido]; // Especificamos la acción requerida y el objeto (el pedido)
	
	    write "REQUEST (cliente): Cliente " + cliente_id + " solicita pedido ('" + pedido + "') al " + string(mi_camarero);
	    estado <- "esperando_respuesta_pedido";
	}
	
	// Este reflex se activa si el camarero acepta la solicitud de tomar el pedido y recibe el agree del pedido
	reflex recibir_agree_pedido when: estado = "esperando_respuesta_pedido" and length(agrees) > 0 {
	    message m <- first(agrees); // coge el primer agree
	    write "Cliente " + cliente_id + ": Camarero aceptó registrar mi pedido.";
	}
	// Este reflex se activa si el camarero rechaza la solicitud 
	reflex recibir_refuse_pedido when: estado = "esperando_respuesta_pedido" and length(refuses) > 0 {
	    message m <- first(refuses); // coge el primer refuse 
	    write "Cliente " + cliente_id + ": Camarero rechazó mi pedido.";
	    estado <- "camarero_asignado"; // vuelve al estado de camarero asignado para intentar que acepte el pedido
	}
	
	// Este reflex se activa cuando el camarero ha finalizado el registrado el pedido y ha informado
	reflex recibir_inform_pedido when: length(informs) > 0 and estado = "esperando_respuesta_pedido" {
	    message m <- first(informs); // Coge el primer inform 
	    write "Cliente " + cliente_id + ": Pedido registrado correctamente.";
	    estado <- "pedido_confirmado"; // cambia sus creencias a pedido confirmado 
	}
	
	

}





experiment protocolo type:gui {
  output {
    display d {
      species cliente;
      species camarero;
}
}
}
