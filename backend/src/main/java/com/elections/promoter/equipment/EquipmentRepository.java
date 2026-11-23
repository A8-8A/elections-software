package com.elections.promoter.equipment;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;

public interface EquipmentRepository extends JpaRepository<Equipment, Long> {

    @Query("select e from Equipment e left join fetch e.lentBy order by e.name asc, e.id asc")
    List<Equipment> findAllDetailed();

    boolean existsByLentById(Long sponsorId);
}
