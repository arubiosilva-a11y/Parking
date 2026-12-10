package es.safareyes.parking.repository;

import es.safareyes.parking.entity.Tarifa;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;

@Repository
public interface ITarifaRepository extends JpaRepository<Tarifa, Integer> {

    List<Tarifa> findAllByOrderByIdTarifaDesc();

    @Query("""
            select t from Tarifa t
            where t.fechaAplicacion <= :fecha or t.fechaActivacionManual <= :fecha
            order by case
                when t.fechaActivacionManual <= :fecha and
                     (t.fechaAplicacion is null or t.fechaAplicacion > :fecha
                      or t.fechaActivacionManual >= t.fechaAplicacion)
                then t.fechaActivacionManual
                else t.fechaAplicacion
            end desc, t.idTarifa desc
            """)
    List<Tarifa> buscarVigentes(@Param("fecha") LocalDateTime fecha, Pageable pagina);

    default Tarifa buscarVigente(LocalDateTime fecha) {
        return buscarVigentes(fecha, PageRequest.of(0, 1)).stream().findFirst().orElse(null);
    }
}
